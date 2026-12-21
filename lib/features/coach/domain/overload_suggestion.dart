import '../../../core/utils/date_utils.dart';
import '../../program/domain/program.dart';
import '../../stats/domain/stats.dart';
import '../../today/domain/coach.dart';
import '../../today/domain/day_log.dart';

/// Suggestion d'auto-coaching : l'objectif d'un exercice est atteint à 100 %
/// plusieurs séances d'affilée, on propose de l'augmenter.
class OverloadSuggestion {
  const OverloadSuggestion({
    required this.skill,
    required this.exercise,
    required this.sessions,
    required this.newTarget,
  });

  final Skill skill;
  final Exercise exercise;

  /// Séances consécutives à 100 % (sur la fenêtre analysée).
  final int sessions;
  final int newTarget;

  int get increase => newTarget - exercise.dailyTarget;

  String get message =>
      '$sessions séances à 100 % sur ${exercise.name}. '
      'Passer à $newTarget reps / jour (+$increase) ?';

  /// Alternative si on préfère garder le volume.
  String get alternative => exercise.isProgression
      ? 'Ou passe à la variante supérieure dans Skills.'
      : 'Ou garde le volume et ralentis le tempo (3 s en descente).';
}

/// Fenêtre d'analyse et nombre de séances d'affilée requis.
const int kOverloadWindowDays = 14;
const int kOverloadSessions = 3;

/// Durée pendant laquelle une suggestion ignorée ne revient pas.
const int kOverloadSnoozeDays = 7;

/// Nouvel objectif : +10 % ou +1 rep par série, le plus petit des deux, et
/// au moins +1.
int nextTarget(int target) {
  final sets = coachTotalSets(target);
  final tenPct = (target * 0.10).ceil();
  final inc = tenPct < sets ? tenPct : sets;
  return target + (inc < 1 ? 1 : inc);
}

int coachTotalSets(int target) {
  final size = setSizeFor(target);
  return (target / size).ceil();
}

/// Analyse les [kOverloadWindowDays] derniers jours (aujourd'hui compris).
/// Une « séance » = un jour où l'exercice a été travaillé (reps > 0).
/// [snoozedUntil] : exerciseId -> date (« AAAA-MM-JJ ») jusqu'à laquelle
/// l'exercice est ignoré.
OverloadSuggestion? suggestOverload({
  required Map<String, DayLog> days,
  required Program program,
  required DateTime today,
  Map<String, String> snoozedUntil = const {},
}) {
  final todayKey = dayKey(today);
  final window = [
    for (var i = 0; i < kOverloadWindowDays; i++)
      days[dayKey(addDays(DateTime(today.year, today.month, today.day), -i))],
  ];
  for (final skill in program.skills) {
    for (final e in skill.exercises) {
      if (e.dailyTarget <= 0) continue;
      final until = snoozedUntil[e.id];
      if (until != null && until.compareTo(todayKey) > 0) continue;
      final sessions = [
        for (final log in window)
          if (log != null && log.repsOf(e.id) > 0) log.repsOf(e.id),
      ];
      if (sessions.length < kOverloadSessions) continue;
      final recent = sessions.take(kOverloadSessions);
      if (recent.every((r) => r >= e.dailyTarget)) {
        return OverloadSuggestion(
          skill: skill,
          exercise: e,
          sessions: kOverloadSessions,
          newTarget: nextTarget(e.dailyTarget),
        );
      }
    }
  }
  return null;
}

/// Programme avec l'objectif d'un exercice remplacé (rien d'autre ne change).
Program withExerciseTarget(Program p, String exerciseId, int target) =>
    p.copyWith(
      skills: [
        for (final s in p.skills)
          Skill(
            id: s.id,
            name: s.name,
            steps: s.steps,
            exercises: [
              for (final e in s.exercises)
                e.id == exerciseId
                    ? Exercise(
                        id: e.id,
                        name: e.name,
                        dailyTarget: target,
                        isProgression: e.isProgression,
                      )
                    : e,
            ],
          ),
      ],
    );
