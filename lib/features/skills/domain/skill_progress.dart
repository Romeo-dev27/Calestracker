import '../../../core/utils/date_utils.dart';
import '../../program/domain/program.dart';
import '../../stats/domain/stats.dart';
import '../../today/domain/day_log.dart';

/// Étapes validées : stepId -> date de validation ("YYYY-MM-DD").
class SkillProgress {
  const SkillProgress([this.validated = const {}]);

  final Map<String, String> validated;

  bool isValidated(ProgressionStep s) => validated.containsKey(s.id);

  /// Index de l'étape en cours = première étape non validée.
  /// Égal à `steps.length` quand la figure est maîtrisée.
  int currentIndex(Skill skill) {
    for (var i = 0; i < skill.steps.length; i++) {
      if (!isValidated(skill.steps[i])) return i;
    }
    return skill.steps.length;
  }

  bool isMastered(Skill skill) =>
      skill.steps.isNotEmpty && currentIndex(skill) >= skill.steps.length;

  /// Valide l'étape en cours (rien ne se passe si la figure est maîtrisée).
  SkillProgress validateCurrent(Skill skill, String date) {
    final i = currentIndex(skill);
    if (i >= skill.steps.length) return this;
    return SkillProgress({...validated, skill.steps[i].id: date});
  }

  /// Annule la dernière validation (étape juste avant l'étape en cours).
  SkillProgress undoLast(Skill skill) {
    final i = currentIndex(skill) - 1;
    if (i < 0) return this;
    return SkillProgress({...validated}..remove(skill.steps[i].id));
  }

  Map<String, dynamic> toJson() => validated;

  factory SkillProgress.fromJson(Map<String, dynamic> j) =>
      SkillProgress({for (final e in j.entries) e.key: e.value as String});
}

/// Volume de reps de la figure par semaine, de la plus ancienne à la plus
/// récente (la dernière valeur est la semaine en cours).
List<int> weeklyVolume(
  Skill skill,
  Map<String, DayLog> days,
  DateTime today, {
  int weeks = 8,
}) {
  final thisWeek = weekStart(today);
  return [
    for (var w = weeks - 1; w >= 0; w--)
      () {
        final start = addDays(thisWeek, -7 * w);
        var total = 0;
        for (var d = 0; d < 7; d++) {
          final log = days[dayKey(addDays(start, d))];
          if (log == null) continue;
          for (final e in skill.exercises) {
            total += log.repsOf(e.id);
          }
        }
        return total;
      }(),
  ];
}
