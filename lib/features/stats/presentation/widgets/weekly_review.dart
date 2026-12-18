import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/charts.dart';
import '../../../../core/widgets/ui.dart';
import '../../../today/domain/day_log.dart';
import '../../../today/presentation/today_providers.dart';
import '../../domain/stats.dart';
import '../stats_providers.dart';

/// Récapitulatif d'une semaine (lundi → dimanche), navigable, avec
/// comparaison à la semaine précédente (sur le même nombre de jours).
class WeeklyReview extends ConsumerStatefulWidget {
  const WeeklyReview({super.key});

  @override
  ConsumerState<WeeklyReview> createState() => _WeeklyReviewState();
}

class _WeeklyReviewState extends ConsumerState<WeeklyReview> {
  int _offset = 0; // 0 = semaine en cours, -1 = précédente...

  @override
  Widget build(BuildContext context) {
    final program = ref.watch(programProvider);
    final days = ref.watch(allDaysProvider);
    final now = clock.now();
    final anchor = addDays(weekStart(now), _offset * 7);
    final s = weeklySummary(days, program, anchor, now);
    final prevStart = addDays(s.start, -7);
    final prev = weeklySummary(
      days,
      program,
      prevStart,
      addDays(prevStart, (s.elapsedDays - 1).clamp(0, 6)),
    );
    final theme = Theme.of(context);
    final p = context.pal;

    int dayReps(DayLog l) =>
        program.allExercises.fold<int>(0, (a, e) => a + l.repsOf(e.id));
    final repsSeries = weekSeries(
      days,
      s.start,
      now,
      (l) => dayReps(l).toDouble(),
    );
    final validSeries = weekSeries(
      days,
      s.start,
      now,
      (l) => isValidated(l, program) ? 1 : 0,
    );
    final discSeries = weekSeries(
      days,
      s.start,
      now,
      (l) =>
          program.discipline.where((d) => l.discipline.contains(d.id)).length /
          (program.discipline.isEmpty ? 1 : program.discipline.length),
    );
    const dayLabels = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Semaine précédente',
              onPressed: () => setState(() => _offset--),
              icon: const Icon(LucideIcons.chevronLeft),
            ),
            Expanded(
              child: Text(
                '${frDate(s.start)} – ${frDate(s.end)}',
                key: const Key('week-range'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall,
              ),
            ),
            IconButton(
              tooltip: 'Semaine suivante',
              onPressed: _offset < 0 ? () => setState(() => _offset++) : null,
              icon: const Icon(LucideIcons.chevronRight),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Bento(
          maxColumns: 3,
          items: [
            BentoItem(
              _Kpi(
                label: 'Reps',
                value: '${s.totalReps}',
                change: percentChange(s.totalReps, prev.totalReps),
                spark: repsSeries,
                color: p.accent,
              ),
            ),
            BentoItem(
              _Kpi(
                label: 'Jours validés',
                value: '${s.validatedDays} / ${s.elapsedDays}',
                change: percentChange(s.validatedDays, prev.validatedDays),
                spark: validSeries,
                color: const Color(0xFF38BDF8),
              ),
            ),
            BentoItem(
              _Kpi(
                label: 'Discipline',
                value: '${(s.disciplinePct * 100).round()} %',
                change: percentChange(s.disciplinePct, prev.disciplinePct),
                spark: discSeries,
                color: const Color(0xFFA78BFA),
              ),
            ),
            BentoItem(
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Volume de la semaine',
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      'Reps par jour',
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    VolumeBars(
                      key: const Key('week-chart'),
                      values: [for (final v in repsSeries) v.round()],
                      labels: dayLabels,
                      height: 170,
                    ),
                  ],
                ),
              ),
              span: 2,
            ),
            BentoItem(
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reps par exercice',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    for (final skill in program.skills)
                      for (final e in skill.exercises)
                        _ExerciseRow(
                          name: e.name,
                          reps: s.repsByExercise[e.id] ?? 0,
                          target: s.targetByExercise[e.id] ?? 0,
                          color: SkillStyle.of(skill.id).color,
                        ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Carte KPI : valeur, variation vs semaine passée et mini-sparkline.
class _Kpi extends StatelessWidget {
  const _Kpi({
    required this.label,
    required this.value,
    required this.change,
    required this.spark,
    required this.color,
  });

  final String label;
  final String value;
  final double? change;
  final List<double> spark;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = change;
    final up = c != null && c >= 0;
    final tone = c == null ? p.muted : (up ? p.accentText : p.danger);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: p.muted, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              fontFeatures: tabular,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                c == null
                    ? LucideIcons.minus
                    : up
                    ? LucideIcons.trendingUp
                    : LucideIcons.trendingDown,
                size: 14,
                color: tone,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  c == null
                      ? 'pas de comparaison'
                      : '${up ? '+' : '−'}${c.abs().round()} % vs sem. passée',
                  style: TextStyle(
                    color: tone,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    fontFeatures: tabular,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Sparkline(values: spark, color: color),
        ],
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({
    required this.name,
    required this.reps,
    required this.target,
    required this.color,
  });

  final String name;
  final int reps;
  final int target;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final ratio = target == 0 ? 0.0 : reps / target;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                '$reps / $target',
                style: TextStyle(color: p.muted, fontFeatures: tabular),
              ),
              SizedBox(
                width: 52,
                child: Text(
                  '${(ratio * 100).round()} %',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: ratio >= 1 ? p.accentText : p.text,
                    fontFeatures: tabular,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          SlimBar(value: ratio, color: color, height: 5),
        ],
      ),
    );
  }
}
