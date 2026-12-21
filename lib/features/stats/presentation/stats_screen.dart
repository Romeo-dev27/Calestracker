import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/ui.dart';
import '../../badges/presentation/badges_showcase.dart';
import '../../records/presentation/records_card.dart';
import '../../today/presentation/today_providers.dart';
import '../domain/stats.dart';
import 'stats_providers.dart';
import 'widgets/day_summary.dart';
import 'widgets/heatmap.dart';
import 'widgets/weekly_review.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(statsTabProvider);
    return PageBody(
      title: 'Stats',
      subtitle: 'Ta progression, semaine après semaine',
      children: [
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 0, label: Text('Vue d\'ensemble')),
            ButtonSegment(value: 1, label: Text('Weekly Review')),
          ],
          selected: {tab},
          onSelectionChanged: (v) =>
              ref.read(statsTabProvider.notifier).select(v.first),
        ),
        const SizedBox(height: 16),
        if (tab == 0) const _Overview() else const WeeklyReview(),
      ],
    );
  }
}

class _Overview extends ConsumerStatefulWidget {
  const _Overview();

  @override
  ConsumerState<_Overview> createState() => _OverviewState();
}

class _OverviewState extends ConsumerState<_Overview> {
  final _grid = HeatmapGrid(kProgramYear);
  late final ScrollController _scroll;
  DateTime? _selected;

  @override
  void initState() {
    super.initState();
    // Fait défiler la heatmap jusqu'à la semaine en cours (si on est en 2027).
    final now = clock.now();
    var x = 0.0;
    if (now.year == kProgramYear) {
      final i = DateTime(
        now.year,
        now.month,
        now.day,
      ).difference(_grid.first).inDays;
      x = (_grid.originOf(i).dx - 120).clamp(0.0, double.infinity);
    }
    _scroll = ScrollController(initialScrollOffset: x);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final streak = ref.watch(streakProvider);
    final days = ref.watch(allDaysProvider);
    final program = ref.watch(programProvider);
    final now = clock.now();
    final sel = _selected;
    final p = context.pal;
    final totals = weeklyTotals(days, program, now);
    final thisWeek = weekStart(now);
    final labels = [
      for (var w = 7; w >= 0; w--)
        () {
          final d = addDays(thisWeek, -7 * w);
          return '${d.day}/${d.month}';
        }(),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Bento(
          items: [
            BentoItem(
              _StreakCard(
                icon: LucideIcons.flame,
                color: p.warning,
                label: 'Streak actuel',
                value: streak.current,
              ),
            ),
            BentoItem(
              _StreakCard(
                icon: LucideIcons.trophy,
                color: p.accentText,
                label: 'Meilleur streak',
                value: streak.best,
              ),
            ),
            BentoItem(
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Volume hebdomadaire',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Reps totales sur les 8 dernières semaines',
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    VolumeBars(
                      key: const Key('volume-chart'),
                      values: totals,
                      labels: labels,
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$kProgramYear',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const HeatmapLegend(),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      controller: _scroll,
                      scrollDirection: Axis.horizontal,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 34, right: 8),
                        child: Heatmap(
                          key: const Key('heatmap'),
                          grid: _grid,
                          days: days,
                          program: program,
                          today: now,
                          selected: sel,
                          onSelect: (d) => setState(() => _selected = d),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Touche une case pour voir le détail du jour.',
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              span: 2,
            ),
            if (sel != null)
              BentoItem(
                DaySummary(date: sel, log: days[dayKey(sel)], program: program),
                span: 2,
              ),
            const BentoItem(BadgesShowcase(), span: 2),
            const BentoItem(RecordsCard()),
            const BentoItem(MilestonesCard()),
          ],
        ),
      ],
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 22, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$value ${value > 1 ? 'jours' : 'jour'}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    fontFeatures: tabular,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(color: context.pal.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
