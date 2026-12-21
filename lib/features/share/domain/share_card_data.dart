import '../../program/domain/program.dart';
import '../../stats/domain/stats.dart';
import '../../today/domain/day_log.dart';

class ShareRow {
  const ShareRow(this.name, this.value, this.target);
  final String name;
  final int value;
  final int target;
  double get ratio => target == 0 ? 0 : (value / target).clamp(0.0, 1.0);
}

class ShareStat {
  const ShareStat(this.label, this.value);
  final String label;
  final String value;
}

/// Tout ce qu'affiche la carte story (jour ou semaine).
class ShareCardData {
  const ShareCardData({
    required this.title,
    required this.subtitle,
    required this.bigValue,
    required this.bigLabel,
    required this.stats,
    required this.rows,
    this.badges = const [],
  });

  final String title;
  final String subtitle;
  final String bigValue;
  final String bigLabel;
  final List<ShareStat> stats;
  final List<ShareRow> rows;

  /// Badges mis en avant (badge vedette en premier), 3 au maximum.
  final List<String> badges;

  ShareCardData withBadges(List<String> titles) => ShareCardData(
    title: title,
    subtitle: subtitle,
    bigValue: bigValue,
    bigLabel: bigLabel,
    stats: stats,
    rows: rows,
    badges: titles.take(3).toList(),
  );

  factory ShareCardData.day({
    required DayLog log,
    required Program program,
    required DateTime date,
    required int streak,
  }) {
    final checked = program.discipline
        .where((d) => log.discipline.contains(d.id))
        .length;
    return ShareCardData(
      title: 'Aujourd\'hui',
      subtitle: frDate(date),
      bigValue: '${(log.progress(program) * 100).round()} %',
      bigLabel: 'de la journée',
      stats: [
        ShareStat('Discipline', '$checked/${program.discipline.length}'),
        ShareStat('Streak', '$streak j'),
        ShareStat('Jour validé', isValidated(log, program) ? 'Oui' : 'Non'),
      ],
      rows: [
        for (final e in program.allExercises)
          ShareRow(e.name, log.repsOf(e.id), e.dailyTarget),
      ],
    );
  }

  factory ShareCardData.week({
    required WeeklySummary summary,
    required Program program,
  }) {
    return ShareCardData(
      title: 'Ma semaine',
      subtitle: '${frDate(summary.start)} – ${frDate(summary.end)}',
      bigValue: '${summary.totalReps}',
      bigLabel: 'reps cette semaine',
      stats: [
        ShareStat(
          'Jours validés',
          '${summary.validatedDays}/${summary.elapsedDays}',
        ),
        ShareStat('Discipline', '${(summary.disciplinePct * 100).round()} %'),
        ShareStat('Exercices', '${program.allExercises.length}'),
      ],
      rows: [
        for (final e in program.allExercises)
          ShareRow(
            e.name,
            summary.repsByExercise[e.id] ?? 0,
            summary.targetByExercise[e.id] ?? 0,
          ),
      ],
    );
  }
}
