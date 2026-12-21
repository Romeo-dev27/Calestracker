import 'program.dart';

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

/// Un jour du split.
class SplitDay {
  const SplitDay(this.title, this.exerciseIds, {this.restHint});

  final String title;

  /// Exercices du jour, dans l'ordre. Vide : repos actif.
  final List<String> exerciseIds;
  final String? restHint;

  bool get isRest => exerciseIds.isEmpty;
}

/// Construit les programmes effectifs (purement, sans toucher au stockage) :
/// le programme enregistré du profil reste la source de vérité.
abstract final class ProgramPlan {
  /// Split hebdomadaire (clé = `DateTime.weekday`, 1 = lundi).
  static const Map<int, SplitDay> week = {
    DateTime.monday: SplitDay('Pull + Core', [
      'pullups',
      'neg-1arm-pullups',
      FoundationIds.chinups,
      'leg-raises',
    ]),
    DateTime.tuesday: SplitDay('Push + Skills', [
      'hspu',
      'no-wall-negatives',
      FoundationIds.dips,
      FoundationIds.pushups,
      FoundationIds.archer,
    ]),
    DateTime.wednesday: SplitDay('Front Lever + Core', [
      'fl-raises',
      'fl-negatives',
      FoundationIds.hollow,
    ]),
    DateTime.thursday: SplitDay('Pull Volume', [
      FoundationIds.chinups,
      'pullups',
      'leg-raises',
    ]),
    DateTime.friday: SplitDay('Push Volume + Weekly Review', [
      FoundationIds.dips,
      FoundationIds.pushups,
      FoundationIds.diamond,
      'hspu',
    ]),
    DateTime.saturday: SplitDay(
      'Repos actif',
      [],
      restHint: 'Mobilité, marche, et si l\'envie est là : tenues de skills.',
    ),
    DateTime.sunday: SplitDay(
      'Repos actif',
      [],
      restHint: 'Récupération. Tenues de skills facultatives, sans pression.',
    ),
  };

  static SplitDay dayOf(int weekday) => week[weekday]!;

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
  static Program hybrid(Program core) {
    final have = {for (final e in core.allExercises) e.id};
    final extra = [
      for (final e in foundations(core))
        if (_hybridFoundations.contains(e.id) && !have.contains(e.id)) e,
    ];
    if (extra.isEmpty) return core;
    return Program(
      skills: [
        ...core.skills,
        Skill(id: FoundationIds.skill, name: _skillName, exercises: extra),
      ],
      discipline: core.discipline,
    );
  }

  /// Plan structuré d'un jour : seuls les exercices du split, regroupés par
  /// figure. Les objectifs du profil priment sur ceux des fondations.
  static Program structured(Program core, int weekday) {
    final day = dayOf(weekday);
    final catalog = {
      for (final e in foundations(core)) e.id: e,
      for (final e in core.allExercises) e.id: e,
    };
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
