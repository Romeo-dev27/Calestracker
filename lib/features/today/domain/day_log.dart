import '../../program/domain/program.dart';
import '../../program/domain/program_mode.dart';

/// Ce qui a été fait un jour donné.
class DayLog {
  const DayLog({
    required this.date,
    this.reps = const {},
    this.discipline = const {},
    this.holds = const {},
    this.mode,
  });

  /// Clé "YYYY-MM-DD".
  final String date;

  /// exerciseId -> répétitions faites.
  final Map<String, int> reps;

  /// ids des cases discipline cochées.
  final Set<String> discipline;

  /// holdId (ex. "front-lever") -> meilleur temps de tenue du jour, en secondes.
  final Map<String, int> holds;

  /// Mode de programme actif quand la journée a été saisie. null : journée
  /// d'avant les modes (ou commencée avant) — évaluée sur le programme du
  /// profil seul, exactement comme avant : aucun streak passé ne bouge.
  final ProgramMode? mode;

  bool get isEmpty => reps.isEmpty && discipline.isEmpty && holds.isEmpty;

  DayLog _copy({
    Map<String, int>? reps,
    Set<String>? discipline,
    Map<String, int>? holds,
    Object? mode = _keep,
  }) => DayLog(
    date: date,
    reps: reps ?? this.reps,
    discipline: discipline ?? this.discipline,
    holds: holds ?? this.holds,
    mode: identical(mode, _keep) ? this.mode : mode as ProgramMode?,
  );

  static const Object _keep = Object();

  /// Marque la journée avec le mode actif. Une journée d'avant les modes,
  /// déjà entamée, n'est jamais re-notée en Hybride (son streak reste
  /// intact) ; passer en Structuré s'applique tout de suite.
  DayLog stamped(ProgramMode active) {
    if (mode == active) return this;
    if (mode == null && active == ProgramMode.hybrid && !isEmpty) return this;
    return _copy(mode: active);
  }

  /// Programme sur lequel cette journée est évaluée (streak, heatmap...).
  Program effectivePlan(Program core) {
    final m = mode;
    if (m == null) return core;
    return ProgramPlan.forMode(core, m, DateTime.parse(date).weekday);
  }

  int repsOf(String exerciseId) => reps[exerciseId] ?? 0;

  DayLog addReps(String exerciseId, int delta) {
    final next = (repsOf(exerciseId) + delta).clamp(0, 9999);
    return _copy(reps: {...reps, exerciseId: next});
  }

  DayLog toggleDiscipline(String id) {
    final next = {...discipline};
    if (!next.remove(id)) next.add(id);
    return _copy(discipline: next);
  }

  /// Enregistre une tenue ; on ne garde que le meilleur temps du jour.
  DayLog recordHold(String holdId, int seconds) {
    if (seconds <= (holds[holdId] ?? 0)) return this;
    return _copy(holds: {...holds, holdId: seconds});
  }

  /// Progression globale 0..1 d'après le mode de la journée : chaque
  /// exercice et chaque case pèse autant.
  double progress(Program p) => progressOn(effectivePlan(p));

  /// Progression par rapport à un programme précis (celui affiché).
  double progressOn(Program p) {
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
    if (mode != null) 'mode': mode!.id,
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
    mode: ProgramMode.tryParse(j['mode']),
  );
}
