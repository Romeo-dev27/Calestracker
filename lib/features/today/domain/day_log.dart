import '../../program/domain/program.dart';

/// Ce qui a été fait un jour donné.
class DayLog {
  const DayLog({
    required this.date,
    this.reps = const {},
    this.discipline = const {},
    this.holds = const {},
  });

  /// Clé "YYYY-MM-DD".
  final String date;

  /// exerciseId -> répétitions faites.
  final Map<String, int> reps;

  /// ids des cases discipline cochées.
  final Set<String> discipline;

  /// holdId (ex. "front-lever") -> meilleur temps de tenue du jour, en secondes.
  final Map<String, int> holds;

  int repsOf(String exerciseId) => reps[exerciseId] ?? 0;

  DayLog addReps(String exerciseId, int delta) {
    final next = (repsOf(exerciseId) + delta).clamp(0, 9999);
    return DayLog(
      date: date,
      reps: {...reps, exerciseId: next},
      discipline: discipline,
      holds: holds,
    );
  }

  DayLog toggleDiscipline(String id) {
    final next = {...discipline};
    if (!next.remove(id)) next.add(id);
    return DayLog(date: date, reps: reps, discipline: next, holds: holds);
  }

  /// Enregistre une tenue ; on ne garde que le meilleur temps du jour.
  DayLog recordHold(String holdId, int seconds) {
    if (seconds <= (holds[holdId] ?? 0)) return this;
    return DayLog(
      date: date,
      reps: reps,
      discipline: discipline,
      holds: {...holds, holdId: seconds},
    );
  }

  /// Progression globale 0..1 : chaque exercice et chaque case pèse autant.
  double progress(Program p) {
    final ex = p.allExercises;
    final units = ex.length + p.discipline.length;
    if (units == 0) return 0;
    var sum = 0.0;
    for (final e in ex) {
      sum += (repsOf(e.id) / e.dailyTarget).clamp(0.0, 1.0);
    }
    for (final d in p.discipline) {
      if (discipline.contains(d.id)) sum += 1;
    }
    return sum / units;
  }

  Map<String, dynamic> toJson() => {
    'date': date,
    'reps': reps,
    'discipline': discipline.toList(),
    'holds': holds,
  };

  factory DayLog.fromJson(Map<String, dynamic> j) => DayLog(
    date: j['date'] as String,
    reps: {
      for (final e in Map<String, dynamic>.from(
        j['reps'] as Map? ?? {},
      ).entries)
        e.key: (e.value as num).toInt(),
    },
    discipline: {...(j['discipline'] as List? ?? []).cast<String>()},
    // Absent des anciennes données : valeur par défaut, rien ne casse.
    holds: {
      for (final e in Map<String, dynamic>.from(
        j['holds'] as Map? ?? {},
      ).entries)
        e.key: (e.value as num).toInt(),
    },
  );
}
