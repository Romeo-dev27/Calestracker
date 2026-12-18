import '../../program/domain/program.dart';
import 'day_log.dart';

/// Ce qu'il reste à faire sur un exercice, découpé en séries.
class CoachLine {
  const CoachLine({
    required this.exercise,
    required this.remaining,
    required this.setSize,
  });

  final Exercise exercise;
  final int remaining;

  /// Taille d'une série conseillée.
  final int setSize;

  int get fullSets => remaining ~/ setSize;
  int get leftover => remaining % setSize;

  /// Nombre de séries restantes (la dernière peut être plus courte).
  int get totalSets => fullSets + (leftover > 0 ? 1 : 0);

  /// "3×10", "3×10 + 4" ou "4".
  String get plan {
    if (fullSets == 0) return '$leftover';
    final base = '$fullSets×$setSize';
    return leftover > 0 ? '$base + $leftover' : base;
  }

  /// Phrase affichée : « Il te reste 3×10 Pull-ups ».
  String get sentence => 'Il te reste $plan ${exercise.name}';

  /// Reps de la prochaine série à valider.
  int get nextSet => remaining >= setSize ? setSize : remaining;
}

/// Taille de série conseillée pour un objectif quotidien.
int setSizeFor(int dailyTarget) {
  if (dailyTarget >= 40) return 10;
  if (dailyTarget >= 6) return 5;
  return dailyTarget < 1 ? 1 : dailyTarget;
}

/// Exercices non terminés, du plus loin de l'objectif au plus proche.
List<CoachLine> coachPlan(Program program, DayLog log) {
  final lines = <CoachLine>[
    for (final e in program.allExercises)
      if (e.dailyTarget > log.repsOf(e.id))
        CoachLine(
          exercise: e,
          remaining: e.dailyTarget - log.repsOf(e.id),
          setSize: setSizeFor(e.dailyTarget),
        ),
  ];
  lines.sort((a, b) {
    final ra = a.remaining / a.exercise.dailyTarget;
    final rb = b.remaining / b.exercise.dailyTarget;
    return rb.compareTo(ra);
  });
  return lines;
}

/// Phrases d'accroche du jour (une par jour, de façon stable).
const List<String> kFocusLines = [
  'La régularité bat l\'intensité. Un jour de plus.',
  'Qualité de la répétition d\'abord, quantité ensuite.',
  'Tu n\'as pas besoin d\'être motivé, seulement de commencer.',
  'Une série propre vaut mieux que trois bâclées.',
  'Respire, serre, tire. Le reste suit.',
  'Les figures se construisent dans les jours ordinaires.',
  'Repos actif, tête froide, objectif net.',
  'Ce que tu valides aujourd\'hui, tu n\'auras plus à le rattraper.',
  'Moins de bruit, plus de barre.',
  'Chaque rep compte, même la dernière.',
];

String focusOfDay(DateTime d) {
  final dayOfYear = d.difference(DateTime(d.year)).inDays;
  return kFocusLines[dayOfYear % kFocusLines.length];
}
