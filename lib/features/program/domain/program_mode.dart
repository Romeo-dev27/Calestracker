import 'program.dart';
import 'week_plan.dart';

export 'week_plan.dart' show SplitDay, WeekPlan;

/// Mode de programme d'un profil : tout, tous les jours (Hybride) ou split
/// hebdomadaire sur 5 jours (Plan structuré). Stocké sous
/// `user:<id>:program_mode` ; absent = [hybrid].
enum ProgramMode {
  hybrid(
    'hybrid',
    'Hybride',
    'Daily All-In',
    'Tout ton programme, chaque jour, plus les fondations : Chin-ups, Dips et Push-ups.',
  ),
  structured(
    'structured',
    'Plan structuré',
    'Split 5 jours',
    'Un split qui tourne sur la semaine : Aujourd\'hui s\'adapte au jour (Pull, Push, Front Lever…).',
  );

  const ProgramMode(this.id, this.label, this.subtitle, this.hint);

  final String id;
  final String label;
  final String subtitle;
  final String hint;

  /// Mode inconnu ou absent : Hybride (aucun profil existant ne change).
  static ProgramMode parse(Object? raw) =>
      ProgramMode.values.where((m) => m.id == raw).firstOrNull ??
      ProgramMode.hybrid;

  /// null si [raw] n'est pas un mode connu (validation de sauvegarde).
  static ProgramMode? tryParse(Object? raw) =>
      ProgramMode.values.where((m) => m.id == raw).firstOrNull;
}

/// Identifiants des exercices « fondations » (nouveaux, additifs).
abstract final class FoundationIds {
  static const skill = 'foundations';
  static const chinups = 'chinups';
  static const dips = 'dips';
  static const pushups = 'pushups';
  static const diamond = 'diamond-push-ups';
  static const archer = 'archer-push-ups';
  static const hollow = 'hollow-body';
}

/// Construit les programmes effectifs (purement, sans toucher au stockage) :
/// le programme enregistré du profil reste la source de vérité.
abstract final class ProgramPlan {
  /// Split hebdomadaire par défaut (clé = `DateTime.weekday`, 1 = lundi).
  static Map<int, SplitDay> get week => WeekPlan.defaults.days;

  /// Jour du split : celui du profil s'il l'a personnalisé, sinon le défaut.
  static SplitDay dayOf(int weekday, [Program? core]) =>
      (core?.week ?? WeekPlan.defaults).dayOf(weekday);

  static int _scaled(int base, double ratio) {
    final v = base * ratio;
    if (v >= 15) return (v / 5).round() * 5;
    return v.round().clamp(3, 15);
  }

  /// Fondations, avec des objectifs proportionnels au volume de tractions du
  /// profil (50 pull-ups/jour = objectifs de référence) : un profil Débutant
  /// reçoit donc des objectifs raisonnables.
  static List<Exercise> foundations(Program core) {
    final pull = core.allExercises
        .where((e) => e.id == 'pullups')
        .map((e) => e.dailyTarget)
        .firstOrNull;
    final r = (pull ?? 50) / 50;
    return [
      Exercise(
        id: FoundationIds.chinups,
        name: 'Chin-ups',
        dailyTarget: _scaled(20, r),
      ),
      Exercise(
        id: FoundationIds.dips,
        name: 'Dips',
        dailyTarget: _scaled(30, r),
      ),
      Exercise(
        id: FoundationIds.pushups,
        name: 'Push-ups',
        dailyTarget: _scaled(50, r),
      ),
      Exercise(
        id: FoundationIds.diamond,
        name: 'Diamond Push-ups',
        dailyTarget: _scaled(10, r),
        isProgression: true,
      ),
      Exercise(
        id: FoundationIds.archer,
        name: 'Archer Push-ups',
        dailyTarget: _scaled(5, r),
        isProgression: true,
      ),
      Exercise(
        id: FoundationIds.hollow,
        name: 'Hollow Body Hold (s)',
        dailyTarget: _scaled(60, r > 1 ? 1 : r),
      ),
    ];
  }

  static const _hybridFoundations = {
    FoundationIds.chinups,
    FoundationIds.dips,
    FoundationIds.pushups,
    FoundationIds.diamond,
    FoundationIds.archer,
  };

  static const _skillName = 'Fondations';

  /// Hybride : le programme du profil + le bloc Fondations, tous les jours.
  /// Un exercice déjà présent dans le programme du profil n'est pas doublé.
  /// Une fois le programme édité en mode Hybride ([Program.foundationsManaged]),
  /// il est la seule source de vérité : rien n'est réajouté.
  static Program hybrid(Program core) {
    if (core.foundationsManaged) return core;
    final have = {for (final e in core.allExercises) e.id};
    final extra = [
      for (final e in foundations(core))
        if (_hybridFoundations.contains(e.id) && !have.contains(e.id)) e,
    ];
    if (extra.isEmpty) return core;
    final hasBlock = core.skills.any((s) => s.id == FoundationIds.skill);
    return core.copyWith(
      skills: hasBlock
          ? [
              for (final s in core.skills)
                s.id == FoundationIds.skill
                    ? Skill(
                        id: s.id,
                        name: s.name,
                        steps: s.steps,
                        exercises: [...s.exercises, ...extra],
                      )
                    : s,
            ]
          : [
              ...core.skills,
              Skill(
                id: FoundationIds.skill,
                name: _skillName,
                exercises: extra,
              ),
            ],
    );
  }

  /// Catalogue des exercices utilisables dans le plan : ceux du profil, puis
  /// les fondations qu'il n'a pas.
  static List<Exercise> catalog(Program core) {
    final have = {for (final e in core.allExercises) e.id};
    return [
      ...core.allExercises,
      for (final e in foundations(core))
        if (!have.contains(e.id)) e,
    ];
  }

  /// Plan structuré d'un jour : seuls les exercices du split, regroupés par
  /// figure. Les objectifs du profil priment sur ceux des fondations.
  static Program structured(Program core, int weekday) {
    final day = dayOf(weekday, core);
    final catalog = {
      for (final e in foundations(core)) e.id: e,
      for (final e in core.allExercises) e.id: e,
    };
    if (day.isRest) {
      return Program(skills: const [], discipline: core.discipline);
    }
    final skills = <Skill>[];
    final placed = <String>{};
    for (final s in core.skills) {
      final ex = [
        for (final id in day.exerciseIds)
          if (s.exercises.any((e) => e.id == id) && placed.add(id))
            s.exercises.firstWhere((e) => e.id == id),
      ];
      if (ex.isNotEmpty) {
        skills.add(
          Skill(id: s.id, name: s.name, steps: s.steps, exercises: ex),
        );
      }
    }
    final rest = [
      for (final id in day.exerciseIds)
        if (!placed.contains(id) && catalog[id] != null) catalog[id]!,
    ];
    if (rest.isNotEmpty) {
      skills.add(
        Skill(id: FoundationIds.skill, name: _skillName, exercises: rest),
      );
    }
    return Program(skills: skills, discipline: core.discipline);
  }

  /// Programme effectif d'un mode un jour donné.
  static Program forMode(Program core, ProgramMode mode, int weekday) =>
      mode == ProgramMode.structured ? structured(core, weekday) : hybrid(core);
}
