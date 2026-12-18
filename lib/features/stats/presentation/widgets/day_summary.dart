import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../program/domain/program.dart';
import '../../../timer/domain/timer_state.dart';
import '../../../today/domain/day_log.dart';
import '../../domain/stats.dart';

/// Résumé d'un jour choisi dans la heatmap.
class DaySummary extends StatelessWidget {
  const DaySummary({
    super.key,
    required this.date,
    required this.log,
    required this.program,
  });

  final DateTime date;
  final DayLog? log;
  final Program program;

  @override
  Widget build(BuildContext context) {
    final l = log;
    final theme = Theme.of(context);
    return Card(
      key: const Key('day-summary'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(frDate(date), style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (l == null)
              const Text(
                'Aucune donnée ce jour-là.',
                style: TextStyle(color: AppColors.textMuted),
              )
            else ...[
              Text(
                '${(l.progress(program) * 100).round()} %'
                '${isValidated(l, program) ? '  ·  jour validé' : ''}',
                style: TextStyle(
                  color: isValidated(l, program)
                      ? AppColors.accent
                      : AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              for (final e in program.allExercises)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(child: Text(e.name)),
                      Text(
                        '${l.repsOf(e.id)} / ${e.dailyTarget}',
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                'Discipline : ${program.discipline.where((d) => l.discipline.contains(d.id)).length} / ${program.discipline.length}',
                style: const TextStyle(color: AppColors.textMuted),
              ),
              for (final h in l.holds.entries)
                Text(
                  'Hold ${HoldKind.values.where((k) => k.id == h.key).map((k) => k.label).firstOrNull ?? h.key} : ${formatClock(h.value)}',
                  style: const TextStyle(color: AppColors.textMuted),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
