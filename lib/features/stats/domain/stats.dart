import '../../../core/utils/date_utils.dart';
import '../../program/domain/program.dart';
import '../../program/domain/program_mode.dart';
import '../../today/domain/day_log.dart';

/// Année suivie par la heatmap.
const int kProgramYear = 2027;

/// "2027-01-15" -> DateTime local (minuit).
DateTime dateFromKey(String key) {
  final p = key.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

/// Jour suivant/précédent sans piège d'heure d'été (on reconstruit la date).
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Un jour est validé quand TOUS les exercices ont atteint leur objectif.
bool isValidated(DayLog? log, Program p) {
  if (log == null) return false;
  final plan = log.effectivePlan(p);
  final ex = plan.allExercises;
  if (ex.isEmpty) {
    // Repos actif (Plan structuré) : validé quand la discipline est cochée.
    return log.mode == ProgramMode.structured &&
        plan.discipline.isNotEmpty &&
        plan.discipline.every((d) => log.discipline.contains(d.id));
  }
  return ex.every((e) => log.repsOf(e.id) >= e.dailyTarget);
}

class StreakStats {
  const StreakStats({required this.current, required this.best});
  final int current;
  final int best;
}

/// Streak actuel et meilleur streak.
/// Le streak actuel ne retombe pas à 0 tant que la journée en cours n'est pas
/// terminée : si aujourd'hui n'est pas encore validé, on compte depuis hier.
StreakStats computeStreaks(
  Map<String, DayLog> days,
  Program p,
  DateTime today,
) {
  final valid = <String>{
    for (final e in days.entries)
      if (isValidated(e.value, p)) e.key,
  };
  var best = 0;
  for (final k in valid) {
    // On ne démarre le comptage qu'au début d'une série.
    if (valid.contains(dayKey(addDays(dateFromKey(k), -1)))) continue;
    var len = 0;
    var d = dateFromKey(k);
    while (valid.contains(dayKey(d))) {
      len++;
      d = addDays(d, 1);
    }
    if (len > best) best = len;
  }
  var d = DateTime(today.year, today.month, today.day);
  if (!valid.contains(dayKey(d))) d = addDays(d, -1);
  var current = 0;
  while (valid.contains(dayKey(d))) {
    current++;
    d = addDays(d, -1);
  }
  return StreakStats(current: current, best: best);
}

/// Lundi de la semaine contenant [d].
DateTime weekStart(DateTime d) =>
    addDays(DateTime(d.year, d.month, d.day), -(d.weekday - 1));

class WeeklySummary {
  const WeeklySummary({
    required this.start,
    required this.elapsedDays,
    required this.repsByExercise,
    required this.targetByExercise,
    required this.totalReps,
    required this.validatedDays,
    required this.disciplinePct,
  });

  final DateTime start;

  /// Jours de la semaine déjà commencés (7 pour une semaine passée).
  final int elapsedDays;
  final Map<String, int> repsByExercise;
  final Map<String, int> targetByExercise;
  final int totalReps;
  final int validatedDays;

  /// 0..1 : cases cochées / cases possibles sur les jours écoulés.
  final double disciplinePct;

  DateTime get end => addDays(start, 6);
}

WeeklySummary weeklySummary(
  Map<String, DayLog> days,
  Program p,
  DateTime anyDayOfWeek,
  DateTime today,
) {
  final start = weekStart(anyDayOfWeek);
  final todayDate = DateTime(today.year, today.month, today.day);
  final reps = {for (final e in p.allExercises) e.id: 0};
  var validated = 0;
  var checked = 0;
  var elapsed = 0;
  for (var i = 0; i < 7; i++) {
    final date = addDays(start, i);
    if (date.isAfter(todayDate)) continue;
    elapsed++;
    final log = days[dayKey(date)];
    if (log == null) continue;
    for (final e in p.allExercises) {
      reps[e.id] = reps[e.id]! + log.repsOf(e.id);
    }
    if (isValidated(log, p)) validated++;
    checked += p.discipline.where((d) => log.discipline.contains(d.id)).length;
  }
  final possible = p.discipline.length * elapsed;
  return WeeklySummary(
    start: start,
    elapsedDays: elapsed,
    repsByExercise: reps,
    targetByExercise: {
      for (final e in p.allExercises) e.id: e.dailyTarget * elapsed,
    },
    totalReps: reps.values.fold(0, (a, b) => a + b),
    validatedDays: validated,
    disciplinePct: possible == 0 ? 0 : checked / possible,
  );
}

const _weekdays = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];
const _months = [
  'janv.',
  'févr.',
  'mars',
  'avr.',
  'mai',
  'juin',
  'juil.',
  'août',
  'sept.',
  'oct.',
  'nov.',
  'déc.',
];

String frMonthShort(int month) => _months[month - 1];

/// "ven. 1 janv."
String frDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

/// Valeur par jour (lundi → dimanche) d'une semaine ; 0 pour les jours futurs
/// ou sans données.
List<double> weekSeries(
  Map<String, DayLog> days,
  DateTime weekStartDate,
  DateTime today,
  double Function(DayLog log) value,
) {
  final todayDate = DateTime(today.year, today.month, today.day);
  return [
    for (var i = 0; i < 7; i++)
      () {
        final date = addDays(weekStartDate, i);
        if (date.isAfter(todayDate)) return 0.0;
        final log = days[dayKey(date)];
        return log == null ? 0.0 : value(log);
      }(),
  ];
}

/// Total de reps par semaine (toutes figures), de la plus ancienne à la
/// semaine en cours.
List<int> weeklyTotals(
  Map<String, DayLog> days,
  Program p,
  DateTime today, {
  int weeks = 8,
}) {
  final thisWeek = weekStart(today);
  return [
    for (var w = weeks - 1; w >= 0; w--)
      () {
        final start = addDays(thisWeek, -7 * w);
        return weekSeries(days, start, today, (l) {
          var t = 0;
          for (final e in p.allExercises) {
            t += l.repsOf(e.id);
          }
          return t.toDouble();
        }).fold<double>(0, (a, b) => a + b).round();
      }(),
  ];
}

/// Variation en % entre deux valeurs ; null si la référence est nulle.
double? percentChange(num current, num previous) =>
    previous == 0 ? null : (current - previous) / previous * 100;
