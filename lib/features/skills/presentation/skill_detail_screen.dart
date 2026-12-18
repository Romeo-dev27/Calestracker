import 'package:clock/clock.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../program/domain/program.dart';
import '../../stats/domain/stats.dart';
import '../../stats/presentation/stats_providers.dart';
import '../../today/presentation/today_providers.dart';
import '../domain/skill_progress.dart';
import 'skills_providers.dart';

class SkillDetailScreen extends ConsumerWidget {
  const SkillDetailScreen({super.key, required this.skillId});

  final String skillId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final program = ref.watch(programProvider);
    final skill = program.skills.where((s) => s.id == skillId).firstOrNull;
    if (skill == null) {
      return const Center(child: Text('Figure introuvable.'));
    }
    final progress = ref.watch(skillProgressProvider);
    final notifier = ref.read(skillProgressProvider.notifier);
    final current = progress.currentIndex(skill);
    final mastered = progress.isMastered(skill);
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 24),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Retour',
              onPressed: () => context.go(Routes.skills),
              icon: const Icon(LucideIcons.chevronLeft),
            ),
            Expanded(
              child: Text(skill.name, style: theme.textTheme.titleLarge),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mastered ? 'Figure maîtrisée' : 'Étape actuelle',
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 4),
                      if (!mastered) ...[
                        Text(
                          skill.steps[current].name,
                          key: const Key('current-step'),
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Prérequis pour valider',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                        Text(skill.steps[current].prerequisite),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            key: const Key('validate-step'),
                            onPressed: () => notifier.validateCurrent(skill),
                            icon: const Icon(LucideIcons.check, size: 18),
                            label: const Text('Valider cette étape'),
                          ),
                        ),
                      ] else
                        Text(
                          'Bravo, toutes les étapes sont validées.',
                          style: theme.textTheme.titleMedium,
                        ),
                      if (current > 0)
                        TextButton(
                          key: const Key('undo-step'),
                          onPressed: () => notifier.undoLast(skill),
                          child: const Text('Annuler la dernière validation'),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Arbre de progression',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < skill.steps.length; i++)
                        _StepRow(
                          step: skill.steps[i],
                          state: progress.isValidated(skill.steps[i])
                              ? _StepState.done
                              : i == current
                              ? _StepState.current
                              : _StepState.locked,
                          date: progress.validated[skill.steps[i].id],
                          isLast: i == skill.steps.length - 1,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _EvolutionChart(skill: skill),
            ],
          ),
        ),
      ],
    );
  }
}

enum _StepState { done, current, locked }

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.step,
    required this.state,
    this.date,
    required this.isLast,
  });

  final ProgressionStep step;
  final _StepState state;
  final String? date;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (state) {
      _StepState.done => (LucideIcons.circleCheck, AppColors.accent),
      _StepState.current => (LucideIcons.circleDot, AppColors.textPrimary),
      _StepState.locked => (LucideIcons.lock, AppColors.textMuted),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.name,
                  style: TextStyle(
                    color: color,
                    fontWeight: state == _StepState.current
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
                Text(
                  state == _StepState.done && date != null
                      ? 'Validée le ${frDate(dateFromKey(date!))}'
                      : step.prerequisite,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Volume de reps de la figure sur les 8 dernières semaines.
class _EvolutionChart extends ConsumerWidget {
  const _EvolutionChart({required this.skill});

  final Skill skill;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(allDaysProvider);
    final now = clock.now();
    final volume = weeklyVolume(skill, days, now);
    final thisWeek = weekStart(now);
    final maxY = volume.reduce((a, b) => a > b ? a : b).toDouble();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Évolution', style: Theme.of(context).textTheme.titleMedium),
            const Text(
              'Reps par semaine (8 dernières semaines)',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              child: LineChart(
                key: const Key('evolution-chart'),
                LineChartData(
                  minY: 0,
                  maxY: maxY < 10 ? 10 : maxY * 1.15,
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppColors.surfaceHigh,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 36,
                        getTitlesWidget: (v, meta) =>
                            v == meta.max || v == meta.min && v != 0
                            ? const SizedBox.shrink()
                            : Text(
                                v.toInt().toString(),
                                style: const TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 10,
                                ),
                              ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        reservedSize: 24,
                        getTitlesWidget: (v, meta) {
                          final i = v.toInt();
                          if (i % 2 != 1) return const SizedBox.shrink();
                          final d = addDays(thisWeek, -7 * (7 - i));
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              '${d.day}/${d.month}',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 10,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineTouchData: const LineTouchData(enabled: true),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < volume.length; i++)
                          FlSpot(i.toDouble(), volume[i].toDouble()),
                      ],
                      isCurved: true,
                      curveSmoothness: 0.2,
                      preventCurveOverShooting: true,
                      color: AppColors.accent,
                      barWidth: 3,
                      dotData: const FlDotData(),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppColors.accent.withValues(alpha: 0.12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
