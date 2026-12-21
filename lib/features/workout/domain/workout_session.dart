import '../../equipment/domain/exercise_substitutions.dart';
import '../../program/domain/program.dart';
import '../../program/domain/program_mode.dart';
import '../../skills/domain/skill_guides.dart';
import '../../skills/domain/skill_progress.dart';
import '../../skills/widgets/form_illustrations/pose_spec.dart';
import '../../timer/domain/timer_state.dart';
import '../../today/domain/coach.dart';
import '../../today/domain/day_log.dart';

/// Un bloc de la séance guidée : un exercice à reps, ou une tenue (hold).
class WorkoutItem {
  const WorkoutItem({
    required this.skillId,
    required this.skillName,
    required this.name,
    required this.sets,
    required this.restSeconds,
    this.exerciseId,
    this.hold,
    this.pose,
    this.safety,
    this.variantOf,
  });

  final String skillId;
  final String skillName;

  /// Exercice à reps (null pour une tenue).
  final String? exerciseId;
  final String name;

  /// Reps (ou secondes pour une tenue) de chaque série.
  final List<int> sets;
  final int restSeconds;

  /// Tenue chronométrée (figure isométrique).
  final HoldKind? hold;

  /// Posture illustrée de l'étape en cours de la figure.
  final PoseId? pose;

  /// Consigne de sécurité de la variante active (mobilier de la maison).
  final String? safety;

  /// Nom de l'exercice standard remplacé (null : exercice standard). Sa
  /// progression reste rattachée à [exerciseId] : rien ne se perd.
  final String? variantOf;

  bool get isAdapted => variantOf != null;

  bool get isHold => hold != null;
}

enum WorkoutPhase { work, rest, done }

/// État immuable de la séance : bloc en cours, série en cours, phase.
class WorkoutSession {
  const WorkoutSession({
    required this.items,
    this.index = 0,
    this.set = 0,
    this.phase = WorkoutPhase.work,
    this.completedSets = 0,
  });

  final List<WorkoutItem> items;
  final int index;
  final int set;
  final WorkoutPhase phase;
  final int completedSets;

  int get totalSets => items.fold(0, (a, i) => a + i.sets.length);
  double get progress => totalSets == 0 ? 1 : completedSets / totalSets;

  bool get isEmpty => items.isEmpty;
  WorkoutItem? get current => index < items.length ? items[index] : null;

  /// Reps (ou secondes) de la série en cours.
  int get currentTarget => current?.sets[set] ?? 0;

  /// Bloc de la prochaine série (le même, ou le suivant).
  WorkoutItem? get upcoming {
    final c = current;
    if (c == null) return null;
    if (set + 1 < c.sets.length) return c;
    return index + 1 < items.length ? items[index + 1] : null;
  }

  /// Série terminée : repos s'il reste une série, sinon fin de séance.
  WorkoutSession completeSet() {
    final c = current;
    if (c == null || phase != WorkoutPhase.work) return this;
    final done = completedSets + 1;
    final lastSetOfItem = set + 1 >= c.sets.length;
    final lastItem = index + 1 >= items.length;
    if (lastSetOfItem && lastItem) {
      return WorkoutSession(
        items: items,
        index: items.length,
        phase: WorkoutPhase.done,
        completedSets: done,
      );
    }
    return WorkoutSession(
      items: items,
      index: lastSetOfItem ? index + 1 : index,
      set: lastSetOfItem ? 0 : set + 1,
      phase: WorkoutPhase.rest,
      completedSets: done,
    );
  }

  /// Fin du repos (ou repos passé) : on enchaîne.
  WorkoutSession endRest() => phase != WorkoutPhase.rest
      ? this
      : WorkoutSession(
          items: items,
          index: index,
          set: set,
          completedSets: completedSets,
        );

  /// Passe le bloc en cours (exercice sauté).
  WorkoutSession skipItem() {
    final c = current;
    if (c == null) return this;
    final skipped = c.sets.length - set;
    if (index + 1 >= items.length) {
      return WorkoutSession(
        items: items,
        index: items.length,
        phase: WorkoutPhase.done,
        completedSets: completedSets + skipped,
      );
    }
    return WorkoutSession(
      items: items,
      index: index + 1,
      completedSets: completedSets + skipped,
    );
  }

  /// Construit la séance du jour : ce qu'il reste à faire sur chaque
  /// exercice, découpé en séries, dans l'ordre du programme ; puis une
  /// tenue quand l'étape en cours de la figure est isométrique.
  static WorkoutSession build({
    required Program program,
    required DayLog log,
    SkillProgress progress = const SkillProgress(),
    AdaptationResolver resolver = AdaptationResolver.none,
  }) {
    final items = <WorkoutItem>[];
    for (final skill in program.skills) {
      StepGuide? guide;
      ProgressionStep? curStep;
      if (skill.steps.isNotEmpty) {
        final i = progress.currentIndex(skill);
        curStep = skill.steps[i >= skill.steps.length ? i - 1 : i];
        guide = guideFor(curStep);
      }
      final rest = guide?.restSeconds ?? 90;
      for (final e in skill.exercises) {
        final remaining = e.dailyTarget - log.repsOf(e.id);
        if (remaining <= 0) continue;
        final line = CoachLine(
          exercise: e,
          remaining: remaining,
          setSize: setSizeFor(e.dailyTarget),
        );
        final alt = resolver.exercise(e);
        items.add(
          WorkoutItem(
            skillId: skill.id,
            skillName: skill.name,
            exerciseId: e.id,
            name: alt?.variant.name ?? e.name,
            variantOf: alt == null ? null : e.name,
            safety: alt?.safety,
            sets: [
              for (var s = 0; s < line.fullSets; s++) line.setSize,
              if (line.leftover > 0) line.leftover,
            ],
            restSeconds: rest,
            pose: alt == null
                ? (kExercisePoses[e.id] ?? guide?.pose)
                : alt.pose,
          ),
        );
      }
      final hold = guide?.hold;
      final secs = guide?.holdSeconds;
      if (hold != null && secs != null && secs > 0) {
        final best = log.holds[hold.id] ?? 0;
        if (best < secs) {
          final holdAlt = curStep == null ? null : resolver.step(curStep);
          items.add(
            WorkoutItem(
              skillId: skill.id,
              skillName: skill.name,
              name: holdAlt == null
                  ? 'Hold ${hold.label}'
                  : 'Hold ${holdAlt.variant.name}',
              variantOf: holdAlt == null ? null : 'Hold ${hold.label}',
              safety: holdAlt?.safety,
              sets: [secs, secs],
              restSeconds: rest,
              hold: hold,
              pose: holdAlt == null ? guide?.pose : holdAlt.pose,
            ),
          );
        }
      }
    }
    return WorkoutSession(
      items: items,
      phase: items.isEmpty ? WorkoutPhase.done : WorkoutPhase.work,
    );
  }
}

/// Schéma propre à un exercice des fondations (sinon : posture de l'étape).
const Map<String, PoseId> kExercisePoses = {
  FoundationIds.chinups: PoseId.chinUp,
  FoundationIds.dips: PoseId.barDips,
  FoundationIds.pushups: PoseId.pushUp,
  FoundationIds.diamond: PoseId.diamondPush,
  FoundationIds.hollow: PoseId.hollow,
};
