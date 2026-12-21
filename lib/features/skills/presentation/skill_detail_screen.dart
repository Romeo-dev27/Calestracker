import 'package:clock/clock.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../equipment/domain/exercise_substitutions.dart';
import '../../equipment/presentation/adaptation_widgets.dart';
import '../../equipment/presentation/equipment_providers.dart';
import '../../profile/domain/profile.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../program/domain/program.dart';
import '../../stats/domain/stats.dart';
import '../../stats/presentation/stats_providers.dart';
import '../../today/presentation/today_providers.dart';
import '../../timer/domain/timer_state.dart';
import '../../timer/presentation/timer_providers.dart';
import '../domain/skill_guides.dart';
import '../domain/skill_insights.dart';
import '../domain/skill_progress.dart';
import '../widgets/form_reminder.dart';
import '../widgets/step_guide_card.dart';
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
    final p = context.pal;
    final style = SkillStyle.of(skill.id);
    final ratio = skill.steps.isEmpty ? 0.0 : current / skill.steps.length;
    final level = ref.watch(levelProvider);
    final resolver = ref.watch(adaptationResolverProvider);
    final beginner = level == Level.beginner;
    final readiness = level == Level.intermediate
        ? skillReadiness(
            skill,
            progress,
            ref.watch(allDaysProvider),
            clock.now(),
          )
        : null;

    void testPosture(StepGuide g) {
      final t = ref.read(timerProvider.notifier);
      t.setMode(TimerMode.hold);
      t.setHoldKind(g.hold!);
      context.go(Routes.timer);
    }

    return PageBody(
      title: skill.name,
      subtitle: 'Arbre de progression',
      trailing: IconButton.filledTonal(
        tooltip: 'Retour',
        onPressed: () => context.go(Routes.skills),
        icon: const Icon(LucideIcons.chevronLeft),
      ),
      children: [
        Bento(
          items: [
            BentoItem(
              AppCard(
                glow: mastered ? p.accent : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Pill(style.badge, color: style.color),
                        const SizedBox(width: 8),
                        Text(
                          mastered ? 'Figure maîtrisée' : 'Étape actuelle',
                          style: TextStyle(color: p.muted),
                        ),
                        const Spacer(),
                        Text(
                          '${(ratio * 100).round()} %',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: style.color,
                            fontFeatures: tabular,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SlimBar(value: ratio, color: style.color, height: 8),
                    if (readiness != null) ...[
                      const SizedBox(height: 12),
                      _ReadinessRow(value: readiness, color: style.color),
                    ],
                    const SizedBox(height: 14),
                    if (skill.steps.isEmpty)
                      Text(
                        'Cette figure n\'a pas encore d\'étapes. Ajoute-les dans '
                        'Plus › Programme › ta figure › Étapes de progression.',
                        style: TextStyle(color: p.muted),
                      )
                    else if (!mastered) ...[
                      Text(
                        skill.steps[current].name,
                        key: const Key('current-step'),
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Prérequis pour valider',
                        style: TextStyle(color: p.muted, fontSize: 12),
                      ),
                      Text(skill.steps[current].prerequisite),
                      const SizedBox(height: 16),
                      if (!beginner)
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
              span: beginner ? 2 : 1,
            ),
            if (beginner)
              for (var i = 0; i < skill.steps.length; i++)
                BentoItem(
                  StepGuideCard(
                    step: skill.steps[i],
                    index: i,
                    color: style.color,
                    status: progress.isValidated(skill.steps[i])
                        ? StepStatus.done
                        : i == current
                        ? StepStatus.current
                        : StepStatus.locked,
                    onTest: guideFor(skill.steps[i]).isHold
                        ? () => testPosture(guideFor(skill.steps[i]))
                        : null,
                    onMaster: () => notifier.validateCurrent(skill),
                    adaptation: resolver.step(skill.steps[i]),
                  ),
                ),
            if (!beginner)
              BentoItem(
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Prérequis par étape',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < skill.steps.length; i++)
                        _StepRow(
                          step: skill.steps[i],
                          color: style.color,
                          state: progress.isValidated(skill.steps[i])
                              ? _StepState.done
                              : i == current
                              ? _StepState.current
                              : _StepState.locked,
                          date: progress.validated[skill.steps[i].id],
                          isLast: i == skill.steps.length - 1,
                          footer: readiness != null && i >= current
                              ? FormReminder(
                                  step: skill.steps[i],
                                  color: style.color,
                                  adaptation: resolver.step(skill.steps[i]),
                                )
                              : null,
                          adaptation: resolver.step(skill.steps[i]),
                          // Cocher l'étape en cours la valide, décocher la
                          // dernière validée l'annule.
                          onTap: i == current
                              ? () => notifier.validateCurrent(skill)
                              : i == current - 1
                              ? () => notifier.undoLast(skill)
                              : null,
                        ),
                    ],
                  ),
                ),
              ),
            BentoItem(
              _EvolutionChart(skill: skill, color: style.color),
              span: 2,
            ),
          ],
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
    required this.color,
    required this.isLast,
    this.date,
    this.onTap,
    this.footer,
    this.adaptation,
  });

  final GearAdaptation? adaptation;
  final ProgressionStep step;
  final _StepState state;
  final Color color;
  final String? date;
  final bool isLast;
  final VoidCallback? onTap;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (icon, tone) = switch (state) {
      _StepState.done => (LucideIcons.circleCheck, p.accentText),
      _StepState.current => (LucideIcons.circleDot, color),
      _StepState.locked => (LucideIcons.lock, p.muted),
    };
    final row = InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: tone),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.name,
                    style: TextStyle(
                      color: state == _StepState.locked ? p.muted : p.text,
                      fontWeight: state == _StepState.current
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                  Text(
                    state == _StepState.done && date != null
                        ? 'Validée le ${frDate(dateFromKey(date!))}'
                        : step.prerequisite,
                    style: TextStyle(color: p.muted, fontSize: 12),
                  ),
                  if (adaptation != null) ...[
                    const SizedBox(height: 4),
                    AdaptationNote(adaptation: adaptation!, choiceKey: step.id),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (footer == null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [row, footer!],
    );
  }
}

/// Préparation estimée à la figure (niveau Intermédiaire).
class _ReadinessRow extends StatelessWidget {
  const _ReadinessRow({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      key: const Key('readiness'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(LucideIcons.gauge, size: 16, color: p.accentText),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Préparation à la figure',
                style: TextStyle(color: p.muted, fontSize: 13),
              ),
            ),
            Text(
              '${(value * 100).round()} %',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: p.accentText,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SlimBar(value: value, color: p.accent, height: 5),
        const SizedBox(height: 4),
        Text(
          'Étapes validées + volume récent sur tes exercices de progression.',
          style: TextStyle(color: p.muted, fontSize: 11),
        ),
      ],
    );
  }
}

/// Volume de reps de la figure sur les 8 dernières semaines.
class _EvolutionChart extends ConsumerWidget {
  const _EvolutionChart({required this.skill, required this.color});

  final Skill skill;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final days = ref.watch(allDaysProvider);
    final now = clock.now();
    final volume = weeklyVolume(skill, days, now);
    final thisWeek = weekStart(now);
    final maxY = volume.reduce((a, b) => a > b ? a : b).toDouble();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Évolution', style: Theme.of(context).textTheme.titleMedium),
          Text(
            'Reps par semaine (8 dernières semaines)',
            style: TextStyle(color: p.muted, fontSize: 12),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 190,
            child: LineChart(
              key: const Key('evolution-chart'),
              LineChartData(
                minY: 0,
                maxY: maxY < 10 ? 10 : maxY * 1.15,
                gridData: FlGridData(
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) =>
                      FlLine(color: p.border, strokeWidth: 1),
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
                              style: TextStyle(
                                color: p.muted,
                                fontSize: 10,
                                fontFeatures: tabular,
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
                            style: TextStyle(color: p.muted, fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  enabled: true,
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => p.surfaceHigh,
                    getTooltipItems: (spots) => [
                      for (final s in spots)
                        LineTooltipItem(
                          '${s.y.round()} reps',
                          TextStyle(
                            color: p.text,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (var i = 0; i < volume.length; i++)
                        FlSpot(i.toDouble(), volume[i].toDouble()),
                    ],
                    isCurved: true,
                    curveSmoothness: 0.25,
                    preventCurveOverShooting: true,
                    color: color,
                    barWidth: 3,
                    dotData: const FlDotData(),
                    belowBarData: BarAreaData(
                      show: true,
                      color: color.withValues(alpha: 0.12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
