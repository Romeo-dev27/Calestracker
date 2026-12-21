import 'week_plan.dart';

/// Un exercice avec son objectif quotidien.
class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.dailyTarget,
    this.isProgression = false,
  });

  final String id;
  final String name;
  final int dailyTarget;

  /// true pour les exercices de progression (négatives, raises...).
  final bool isProgression;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'dailyTarget': dailyTarget,
    'isProgression': isProgression,
  };

  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(
    id: j['id'] as String,
    name: j['name'] as String,
    dailyTarget: (j['dailyTarget'] as num).toInt(),
    isProgression: j['isProgression'] as bool? ?? false,
  );
}

/// Une étape de l'arbre de progression d'une figure.
class ProgressionStep {
  const ProgressionStep({
    required this.id,
    required this.name,
    required this.prerequisite,
  });

  final String id;
  final String name;

  /// Critère à atteindre pour valider l'étape (texte libre).
  final String prerequisite;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'prerequisite': prerequisite,
  };

  factory ProgressionStep.fromJson(Map<String, dynamic> j) => ProgressionStep(
    id: j['id'] as String,
    name: j['name'] as String,
    prerequisite: j['prerequisite'] as String? ?? '',
  );
}

/// Un objectif principal (figure) regroupant ses exercices et ses étapes.
class Skill {
  const Skill({
    required this.id,
    required this.name,
    required this.exercises,
    this.steps = const [],
  });

  final String id;
  final String name;
  final List<Exercise> exercises;

  /// Étapes dans l'ordre : la dernière est la figure finale.
  final List<ProgressionStep> steps;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'exercises': exercises.map((e) => e.toJson()).toList(),
    'steps': steps.map((s) => s.toJson()).toList(),
  };

  factory Skill.fromJson(Map<String, dynamic> j) => Skill(
    id: j['id'] as String,
    name: j['name'] as String,
    exercises: (j['exercises'] as List)
        .map((e) => Exercise.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    // Données enregistrées avant l'arbre de progression : on reprend les
    // étapes par défaut de la figure, sans rien perdre du reste.
    steps: j['steps'] == null
        ? Program.defaultStepsFor(j['id'] as String)
        : (j['steps'] as List)
              .map(
                (e) => ProgressionStep.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList(),
  );
}

class DisciplineItem {
  const DisciplineItem({required this.id, required this.label});

  final String id;
  final String label;

  Map<String, dynamic> toJson() => {'id': id, 'label': label};

  factory DisciplineItem.fromJson(Map<String, dynamic> j) =>
      DisciplineItem(id: j['id'] as String, label: j['label'] as String);
}

class Program {
  const Program({
    required this.skills,
    required this.discipline,
    this.week,
    this.foundationsManaged = false,
  });

  final List<Skill> skills;
  final List<DisciplineItem> discipline;

  /// Split du mode « Plan structuré » personnalisé par le profil. null : le
  /// split par défaut (aucun profil existant ne change).
  final WeekPlan? week;

  /// true une fois le programme édité en mode Hybride : le bloc Fondations
  /// (ou son absence) est alors celui du profil, plus rien n'est réajouté.
  final bool foundationsManaged;

  List<Exercise> get allExercises => [for (final s in skills) ...s.exercises];

  /// Copie qui garde le split et l'état des fondations (les éditeurs ne
  /// doivent jamais les perdre en reconstruisant un programme).
  Program copyWith({
    List<Skill>? skills,
    List<DisciplineItem>? discipline,
    WeekPlan? week,
    bool? foundationsManaged,
  }) => Program(
    skills: skills ?? this.skills,
    discipline: discipline ?? this.discipline,
    week: week ?? this.week,
    foundationsManaged: foundationsManaged ?? this.foundationsManaged,
  );

  Map<String, dynamic> toJson() => {
    'skills': skills.map((s) => s.toJson()).toList(),
    'discipline': discipline.map((d) => d.toJson()).toList(),
    if (week != null) 'week': week!.toJson(),
    if (foundationsManaged) 'foundationsManaged': true,
  };

  factory Program.fromJson(Map<String, dynamic> j) => Program(
    skills: (j['skills'] as List)
        .map((s) => Skill.fromJson(Map<String, dynamic>.from(s as Map)))
        .toList(),
    discipline: (j['discipline'] as List)
        .map(
          (d) => DisciplineItem.fromJson(Map<String, dynamic>.from(d as Map)),
        )
        .toList(),
    week: WeekPlan.tryParse(j['week']),
    foundationsManaged: j['foundationsManaged'] == true,
  );

  /// Programme 2027 pré-chargé au premier lancement.
  static const defaults = Program(
    skills: [
      Skill(
        id: 'pull',
        name: 'Muscle Up / 1-Arm Pull-Up',
        steps: _pullSteps,
        exercises: [
          Exercise(id: 'pullups', name: 'Pull-ups', dailyTarget: 50),
          Exercise(
            id: 'neg-1arm-pullups',
            name: 'Negative 1-Arm Pull-ups',
            dailyTarget: 10,
            isProgression: true,
          ),
        ],
      ),
      Skill(
        id: 'handstand',
        name: '1-Arm Handstand / HSPU',
        steps: _handstandSteps,
        exercises: [
          Exercise(id: 'hspu', name: 'HSPU', dailyTarget: 20),
          Exercise(
            id: 'no-wall-negatives',
            name: 'No-Wall Negatives',
            dailyTarget: 5,
            isProgression: true,
          ),
        ],
      ),
      Skill(
        id: 'front-lever',
        name: 'Front Lever',
        steps: _frontLeverSteps,
        exercises: [
          Exercise(id: 'leg-raises', name: 'Leg Raises', dailyTarget: 50),
          Exercise(
            id: 'fl-raises',
            name: 'Front Lever raises',
            dailyTarget: 10,
            isProgression: true,
          ),
          Exercise(
            id: 'fl-negatives',
            name: 'Front negatives',
            dailyTarget: 10,
            isProgression: true,
          ),
        ],
      ),
    ],
    discipline: [
      DisciplineItem(
        id: 'eating',
        label: 'No Sugar / Protein Daily / Eating Program respecté',
      ),
      DisciplineItem(id: 'sleep', label: 'Sleep 100 % Fixed (8h)'),
      DisciplineItem(id: 'focus', label: 'No Distractions'),
    ],
  );

  static const _pullSteps = [
    ProgressionStep(
      id: 'pull-1',
      name: 'Pull-ups stricts',
      prerequisite: '15 pull-ups stricts propres',
    ),
    ProgressionStep(
      id: 'pull-2',
      name: 'Pull-ups explosifs',
      prerequisite: '10 pull-ups poitrine à la barre',
    ),
    ProgressionStep(
      id: 'pull-3',
      name: 'Muscle-up négatif',
      prerequisite: '5 négatives de muscle-up contrôlées (5 s)',
    ),
    ProgressionStep(
      id: 'pull-4',
      name: 'Muscle-up',
      prerequisite: '1 muscle-up propre, sans élan',
    ),
    ProgressionStep(
      id: 'pull-5',
      name: 'Archer pull-up',
      prerequisite: '8 archer pull-ups par côté',
    ),
    ProgressionStep(
      id: 'pull-6',
      name: 'Négative 1-Arm Pull-up',
      prerequisite: '5 négatives 1 bras (5 s) par côté',
    ),
    ProgressionStep(
      id: 'pull-7',
      name: '1-Arm Pull-up',
      prerequisite: '1 traction à un bras complète',
    ),
  ];

  static const _handstandSteps = [
    ProgressionStep(
      id: 'hs-1',
      name: 'Handstand au mur',
      prerequisite: '60 s au mur, ventre au mur',
    ),
    ProgressionStep(
      id: 'hs-2',
      name: 'HSPU négatives (mur)',
      prerequisite: '5 négatives contrôlées (5 s)',
    ),
    ProgressionStep(
      id: 'hs-3',
      name: 'HSPU au mur',
      prerequisite: '10 HSPU au mur',
    ),
    ProgressionStep(
      id: 'hs-4',
      name: 'Handstand libre',
      prerequisite: '30 s sans mur',
    ),
    ProgressionStep(
      id: 'hs-5',
      name: 'Négatives no-wall',
      prerequisite: '5 négatives no-wall contrôlées',
    ),
    ProgressionStep(
      id: 'hs-6',
      name: 'HSPU no-wall',
      prerequisite: '5 HSPU sans mur',
    ),
    ProgressionStep(
      id: 'hs-7',
      name: '1-Arm Handstand',
      prerequisite: '5 s sur un bras',
    ),
  ];

  static const _frontLeverSteps = [
    ProgressionStep(
      id: 'fl-1',
      name: 'Tuck Front Lever',
      prerequisite: '15 s en tuck',
    ),
    ProgressionStep(
      id: 'fl-2',
      name: 'Advanced tuck',
      prerequisite: '12 s en advanced tuck',
    ),
    ProgressionStep(
      id: 'fl-3',
      name: 'One-leg Front Lever',
      prerequisite: '10 s par jambe',
    ),
    ProgressionStep(
      id: 'fl-4',
      name: 'Straddle Front Lever',
      prerequisite: '8 s en straddle',
    ),
    ProgressionStep(
      id: 'fl-5',
      name: 'Full Front Lever',
      prerequisite: '5 s en full',
    ),
  ];

  /// Étapes par défaut d'une figure connue (vide pour une figure inconnue).
  static List<ProgressionStep> defaultStepsFor(String skillId) =>
      switch (skillId) {
        'pull' => _pullSteps,
        'handstand' => _handstandSteps,
        'front-lever' => _frontLeverSteps,
        _ => const [],
      };
}
