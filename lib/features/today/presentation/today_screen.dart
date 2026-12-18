import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../stats/presentation/stats_providers.dart';
import 'today_providers.dart';
import 'widgets/exercise_tile.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final program = ref.watch(programProvider);
    final log = ref.watch(todayProvider);
    final notifier = ref.read(todayProvider.notifier);
    final progress = log.progress(program);
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text('Aujourd\'hui', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 2),
        Text(log.date, style: const TextStyle(color: AppColors.textMuted)),
        const SizedBox(height: 16),
        if (clock.now().weekday == DateTime.friday) ...[
          Card(
            child: ListTile(
              key: const Key('friday-banner'),
              leading: const Icon(
                LucideIcons.clipboardCheck,
                color: AppColors.accent,
              ),
              title: const Text('C\'est vendredi : Weekly Review'),
              subtitle: const Text('Fais le bilan de ta semaine.'),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () {
                ref.read(statsTabProvider.notifier).select(1);
                context.go(Routes.stats);
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
        _GlobalProgress(value: progress),
        const SizedBox(height: 16),
        for (final skill in program.skills) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(skill.name, style: theme.textTheme.titleMedium),
                  for (final e in skill.exercises)
                    ExerciseTile(
                      exercise: e,
                      reps: log.repsOf(e.id),
                      onAdd: (d) => notifier.addReps(e.id, d),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text('Discipline', style: theme.textTheme.titleMedium),
                ),
                for (final d in program.discipline)
                  CheckboxListTile(
                    value: log.discipline.contains(d.id),
                    onChanged: (_) => notifier.toggleDiscipline(d.id),
                    title: Text(d.label),
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: AppColors.accent,
                    checkColor: AppColors.background,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GlobalProgress extends StatelessWidget {
  const _GlobalProgress({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final pct = (value * 100).round();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '$pct %',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'de la journée',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: value),
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
                builder: (_, v, __) => LinearProgressIndicator(
                  value: v,
                  minHeight: 10,
                  backgroundColor: AppColors.surfaceHigh,
                  color: AppColors.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
