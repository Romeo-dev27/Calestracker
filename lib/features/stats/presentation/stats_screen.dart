import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text('Stats', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _StreakCard(
                icon: LucideIcons.flame,
                label: 'Streak actuel',
                value: streak.current,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StreakCard(
                icon: LucideIcons.trophy,
                label: 'Meilleur streak',
                value: streak.best,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$kProgramYear',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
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
                const SizedBox(height: 8),
                const Text(
                  'Touche une case pour voir le détail du jour.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        if (sel != null) ...[
          const SizedBox(height: 12),
          DaySummary(date: sel, log: days[dayKey(sel)], program: program),
        ],
      ],
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: AppColors.accent),
            const SizedBox(height: 8),
            Text(
              '$value ${value > 1 ? 'jours' : 'jour'}',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              label,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
