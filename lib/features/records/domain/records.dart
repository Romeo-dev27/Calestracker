import '../../program/domain/program.dart';
import '../../stats/domain/stats.dart';
import '../../timer/domain/timer_state.dart';
import '../../today/domain/day_log.dart';

/// Meilleurs scores connus (hors jour exclu), pour détecter un record battu.
class RecordBaseline {
  const RecordBaseline({this.reps = const {}, this.holds = const {}});

  /// exerciseId -> meilleur nombre de reps sur un jour.
  final Map<String, int> reps;

  /// holdId -> meilleure tenue en secondes.
  final Map<String, int> holds;

  static RecordBaseline fromDays(
    Map<String, DayLog> days, {
    String? excludeDate,
  }) {
    final reps = <String, int>{};
    final holds = <String, int>{};
    for (final log in days.values) {
      if (log.date == excludeDate) continue;
      for (final e in log.reps.entries) {
        if (e.value > (reps[e.key] ?? 0)) reps[e.key] = e.value;
      }
      for (final e in log.holds.entries) {
        if (e.value > (holds[e.key] ?? 0)) holds[e.key] = e.value;
      }
    }
    return RecordBaseline(reps: reps, holds: holds);
  }
}

/// Un record personnel battu à l'instant (affiché en toast + badge).
class PrEvent {
  const PrEvent({
    required this.label,
    required this.value,
    required this.previous,
    required this.isHold,
  });

  final String label;
  final int value;
  final int previous;
  final bool isHold;

  String get message => isHold
      ? 'Nouveau record : $label ${value}s (avant : ${previous}s)'
      : 'Nouveau record : $value $label (avant : $previous)';
}

/// Un record affiché dans la liste « Records ».
class PersonalRecord {
  const PersonalRecord({
    required this.label,
    required this.value,
    required this.unit,
    required this.date,
    required this.isHold,
  });

  final String label;
  final int value;
  final String unit;
  final String date;
  final bool isHold;
}

List<PersonalRecord> computeRecords(Map<String, DayLog> days, Program p) {
  final out = <PersonalRecord>[];
  for (final e in p.allExercises) {
    int best = 0;
    String date = '';
    for (final log in days.values) {
      final v = log.repsOf(e.id);
      if (v > best || (v == best && v > 0 && log.date.compareTo(date) < 0)) {
        best = v;
        date = log.date;
      }
    }
    if (best > 0) {
      out.add(
        PersonalRecord(
          label: e.name,
          value: best,
          unit: 'reps',
          date: date,
          isHold: false,
        ),
      );
    }
  }
  for (final k in HoldKind.values) {
    int best = 0;
    String date = '';
    for (final log in days.values) {
      final v = log.holds[k.id] ?? 0;
      if (v > best) {
        best = v;
        date = log.date;
      }
    }
    if (best > 0) {
      out.add(
        PersonalRecord(
          label: 'Hold ${k.label}',
          value: best,
          unit: 's',
          date: date,
          isHold: true,
        ),
      );
    }
  }
  return out;
}

/// Un jalon à débloquer (badge).
class Milestone {
  const Milestone({
    required this.id,
    required this.title,
    required this.description,
    required this.current,
    required this.target,
  });

  final String id;
  final String title;
  final String description;
  final int current;
  final int target;

  bool get achieved => current >= target;
  double get ratio => (current / target).clamp(0.0, 1.0);
}

List<Milestone> computeMilestones(
  Map<String, DayLog> days,
  Program p,
  StreakStats streak,
) {
  var total = 0;
  var perfect = 0;
  for (final log in days.values) {
    for (final e in p.allExercises) {
      total += log.repsOf(e.id);
    }
    if (isValidated(log, p)) perfect++;
  }
  Milestone m(String id, String title, String desc, int cur, int target) =>
      Milestone(
        id: id,
        title: title,
        description: desc,
        current: cur,
        target: target,
      );
  return [
    m(
      'first-day',
      'Première journée parfaite',
      'Tous les objectifs du jour',
      perfect,
      1,
    ),
    m('streak-7', 'Semaine de feu', '7 jours de suite', streak.best, 7),
    m('streak-30', 'Mois de fer', '30 jours de suite', streak.best, 30),
    m('streak-100', 'Centurion', '100 jours de suite', streak.best, 100),
    m('days-25', '25 jours validés', 'Au total', perfect, 25),
    m('reps-1k', '1 000 reps', 'Volume cumulé', total, 1000),
    m('reps-10k', '10 000 reps', 'Volume cumulé', total, 10000),
    m('reps-50k', '50 000 reps', 'Volume cumulé', total, 50000),
  ];
}
