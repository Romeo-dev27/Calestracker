import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/ui.dart';
import '../../../profile/presentation/profile_providers.dart';
import '../../../program/domain/program.dart';
import '../../../skills/presentation/skills_providers.dart';
import '../../../stats/domain/stats.dart';
import '../../../stats/presentation/stats_providers.dart';
import '../../domain/coach.dart';
import '../today_providers.dart';

/// « Il te reste 3×10 Pull-ups » : le calculateur de séries du jour.
class CoachCard extends ConsumerWidget {
  const CoachCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final program = ref.watch(programProvider);
    final log = ref.watch(todayProvider);
    final lines = coachPlan(program, log);
    if (lines.isEmpty) {
      return AppCard(
        key: const Key('coach-done'),
        glow: p.accent,
        child: Row(
          children: [
            Icon(LucideIcons.partyPopper, color: p.accentText),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Tout est validé pour aujourd\'hui. Repose-toi, tu l\'as mérité.',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    }
    final sets = lines.fold<int>(0, (a, l) => a + l.totalSets);
    final reps = lines.fold<int>(0, (a, l) => a + l.remaining);
    return AppCard(
      key: const Key('coach-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.target, size: 18, color: p.accentText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'COACH',
                  style: displayStyle(20, color: p.text, letterSpacing: 1),
                ),
              ),
              Pill('$sets séries · $reps reps', color: p.accentText),
            ],
          ),
          const SizedBox(height: 10),
          for (final l in lines.take(4))
            _CoachRow(
              line: l,
              color: SkillStyle.of(_skillOf(program, l.exercise.id)).color,
              onValidate: () {
                HapticFeedback.mediumImpact();
                ref
                    .read(todayProvider.notifier)
                    .addReps(l.exercise.id, l.nextSet);
              },
            ),
          if (lines.length > 4)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '+ ${lines.length - 4} autres exercices',
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

String _skillOf(Program program, String exerciseId) =>
    program.skills
        .where((s) => s.exercises.any((e) => e.id == exerciseId))
        .map((s) => s.id)
        .firstOrNull ??
    '';

class _CoachRow extends StatelessWidget {
  const _CoachRow({
    required this.line,
    required this.color,
    required this.onValidate,
  });

  final CoachLine line;
  final Color color;
  final VoidCallback onValidate;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 34,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.sentence,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                Text(
                  '${line.remaining} reps · ${line.totalSets} série${line.totalSets > 1 ? 's' : ''}',
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PressScale(
            onTap: onValidate,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: color.withValues(alpha: 0.35)),
              ),
              child: Text(
                '+${line.nextSet}',
                key: Key('coach-add-${line.exercise.id}'),
                style: displayStyle(22, color: p.text),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Mini-heatmap de la semaine en cours (lundi → dimanche).
class WeekStripCard extends ConsumerWidget {
  const WeekStripCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final days = ref.watch(allDaysProvider);
    final program = ref.watch(programProvider);
    final now = clock.now();
    final start = weekStart(now);
    final today = DateTime(now.year, now.month, now.day);
    const letters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return AppCard(
      key: const Key('week-strip'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Cette semaine'),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Builder(
                    builder: (_) {
                      final date = addDays(start, i);
                      final log = days[dayKey(date)];
                      final value = log?.progress(program) ?? 0;
                      final future = date.isAfter(today);
                      final isToday = date == today;
                      final done = isValidated(log, program);
                      return Column(
                        children: [
                          Text(
                            letters[i],
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isToday ? p.accentText : p.muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            height: 38,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              color: future
                                  ? Colors.transparent
                                  : Color.lerp(
                                      p.surfaceHigh,
                                      p.accent,
                                      value.clamp(0.0, 1.0) * 0.9,
                                    ),
                              border: Border.all(
                                color: isToday ? p.accent : p.border,
                                width: isToday ? 1.6 : 1,
                              ),
                            ),
                            child: done
                                ? Icon(
                                    LucideIcons.check,
                                    size: 16,
                                    color: p.onAccent,
                                  )
                                : null,
                          ),
                        ],
                      );
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Prochain objectif : l'étape en cours de la figure visée.
class NextGoalCard extends ConsumerWidget {
  const NextGoalCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final program = ref.watch(programProvider);
    final progress = ref.watch(skillProgressProvider);
    final goalId = ref.watch(activeProfileProvider)?.goal.skillId;
    final candidates = program.skills.where((s) => s.steps.isNotEmpty);
    Skill? skill = candidates.where((s) => s.id == goalId).firstOrNull;
    // Sans objectif précis : la figure la moins avancée qui reste à gravir.
    skill ??=
        (candidates.where((s) => !progress.isMastered(s)).toList()..sort(
              (a, b) => (progress.currentIndex(a) / a.steps.length).compareTo(
                progress.currentIndex(b) / b.steps.length,
              ),
            ))
            .firstOrNull;
    if (skill == null) {
      return AppCard(
        child: Text(
          'Ajoute des figures avec leurs étapes dans Plus › Programme pour '
          'suivre ton prochain objectif ici.',
          style: TextStyle(color: p.muted),
        ),
      );
    }
    final idx = progress.currentIndex(skill);
    final mastered = idx >= skill.steps.length;
    final style = SkillStyle.of(skill.id);
    final step = mastered ? null : skill.steps[idx];
    return AppCard(
      key: const Key('next-goal'),
      onTap: () => context.go('${Routes.skills}/${skill!.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: SectionLabel('Prochain objectif')),
              Pill(style.badge, color: style.color),
            ],
          ),
          Text(
            mastered ? '${skill.name} : maîtrisé' : step!.name.toUpperCase(),
            style: displayStyle(30, color: p.text, height: 1.05),
          ),
          const SizedBox(height: 6),
          Text(
            mastered
                ? 'Toutes les étapes sont validées. Bravo.'
                : step!.prerequisite,
            style: TextStyle(color: p.muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          SlimBar(value: idx / skill.steps.length, color: style.color),
          const SizedBox(height: 6),
          Text(
            'Étape ${mastered ? skill.steps.length : idx + 1} / ${skill.steps.length} · ${skill.name}',
            style: TextStyle(color: p.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Résumé du volume : reps du jour, de la semaine, tendance.
class VolumeCard extends ConsumerWidget {
  const VolumeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final program = ref.watch(programProvider);
    final plan = ref.watch(todayPlanProvider);
    final log = ref.watch(todayProvider);
    final days = ref.watch(allDaysProvider);
    final now = clock.now();
    final totals = weeklyTotals(days, program, now, weeks: 2);
    final week = totals.last;
    final change = percentChange(week, totals.first);
    final today = plan.allExercises.fold<int>(
      0,
      (a, e) => a + log.repsOf(e.id),
    );
    final target = plan.allExercises.fold<int>(0, (a, e) => a + e.dailyTarget);
    return AppCard(
      key: const Key('volume-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Volume'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _Stat(
                  value: '$today',
                  unit: '/ $target',
                  label: 'reps aujourd\'hui',
                ),
              ),
              Expanded(
                child: _Stat(
                  value: '$week',
                  unit: '',
                  label: 'reps cette semaine',
                ),
              ),
            ],
          ),
          if (change != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  change >= 0
                      ? LucideIcons.trendingUp
                      : LucideIcons.trendingDown,
                  size: 16,
                  color: change >= 0 ? p.accentText : p.danger,
                ),
                const SizedBox(width: 6),
                Text(
                  '${change >= 0 ? '+' : ''}${change.round()} % vs semaine passée',
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.unit, required this.label});
  final String value;
  final String unit;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: value,
                style: displayStyle(40, color: p.text),
              ),
              if (unit.isNotEmpty)
                TextSpan(
                  text: ' $unit',
                  style: displayStyle(
                    20,
                    color: p.muted,
                    weight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
        Text(label, style: TextStyle(color: p.muted, fontSize: 12)),
      ],
    );
  }
}

/// Phrase du jour.
class FocusCard extends StatelessWidget {
  const FocusCard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return AppCard(
      key: const Key('focus-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Focus du jour'),
          Text(
            '« ${focusOfDay(clock.now())} »',
            style: displayStyle(
              26,
              color: p.text,
              weight: FontWeight.w600,
              height: 1.12,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Records battus aujourd'hui (n'apparaît que s'il y en a).
class TodayRecordsCard extends ConsumerWidget {
  const TodayRecordsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final ids = ref.watch(todayRecordsProvider);
    if (ids.isEmpty) return const SizedBox.shrink();
    final program = ref.watch(programProvider);
    final log = ref.watch(todayProvider);
    return AppCard(
      key: const Key('today-records'),
      glow: p.warning,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.trophy, size: 18, color: p.warning),
              const SizedBox(width: 8),
              Text(
                'RECORDS DU JOUR',
                style: displayStyle(20, color: p.text, letterSpacing: 1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final e in program.allExercises.where((e) => ids.contains(e.id)))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                '${e.name} · ${log.repsOf(e.id)} reps',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }
}
