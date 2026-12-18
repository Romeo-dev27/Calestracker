import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../today/presentation/today_providers.dart';
import '../../domain/stats.dart';
import '../stats_providers.dart';

/// Récapitulatif d'une semaine (lundi → dimanche), navigable.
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
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
        Row(
          children: [
            Expanded(
              child: _Metric(label: 'Reps', value: '${s.totalReps}'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Metric(
                label: 'Jours validés',
                value: '${s.validatedDays} / ${s.elapsedDays}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Metric(
                label: 'Discipline',
                value: '${(s.disciplinePct * 100).round()} %',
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
                Text('Reps par exercice', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final e in program.allExercises)
                  _ExerciseRow(
                    name: e.name,
                    reps: s.repsByExercise[e.id] ?? 0,
                    target: s.targetByExercise[e.id] ?? 0,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({
    required this.name,
    required this.reps,
    required this.target,
  });

  final String name;
  final int reps;
  final int target;

  @override
  Widget build(BuildContext context) {
    final ratio = target == 0 ? 0.0 : (reps / target).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(name)),
              Text(
                '$reps / $target',
                style: const TextStyle(color: AppColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 5,
              backgroundColor: AppColors.surfaceHigh,
              color: ratio >= 1 ? AppColors.accent : AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
