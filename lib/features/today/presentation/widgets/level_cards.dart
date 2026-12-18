import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/ui.dart';
import '../../../profile/presentation/profile_providers.dart';
import '../../../skills/domain/skill_guides.dart';
import '../../../skills/domain/skill_insights.dart';
import '../../../skills/presentation/skills_providers.dart';
import '../../../stats/presentation/stats_providers.dart';
import '../../../timer/presentation/timer_providers.dart';
import '../today_providers.dart';

// ─────────────────────────── Débutant ───────────────────────────

/// Cases d'échauffement cochées aujourd'hui ("YYYY-MM-DD:id"). En mémoire :
/// un échauffement se refait chaque jour, rien à persister dans Hive.
class WarmupNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  String _key(String id) => '${dayKey(clock.now())}:$id';

  bool isDone(String id) => state.contains(_key(id));

  void toggle(String id) {
    final k = _key(id);
    state = state.contains(k) ? ({...state}..remove(k)) : {...state, k};
  }
}

final warmupProvider = NotifierProvider<WarmupNotifier, Set<String>>(
  WarmupNotifier.new,
);

/// Échauffement articulaire rapide (poignets, épaules) avant la séance.
class WarmupCard extends ConsumerWidget {
  const WarmupCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final done = ref.watch(warmupProvider);
    final today = dayKey(clock.now());
    final count = kWarmup.where((w) => done.contains('$today:${w.id}')).length;
    final all = count == kWarmup.length;
    return AppCard(
      key: const Key('warmup-card'),
      glow: all ? p.accent : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.flame, size: 18, color: p.accentText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ÉCHAUFFEMENT · 3 MIN',
                  style: displayStyle(20, color: p.text, letterSpacing: 1),
                ),
              ),
              Pill('$count / ${kWarmup.length}', color: p.accentText),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            all
                ? 'Articulations prêtes : bonne séance.'
                : 'Poignets et épaules d\'abord : ça évite les bobos.',
            style: TextStyle(color: p.muted, fontSize: 13),
          ),
          const SizedBox(height: 6),
          for (final w in kWarmup)
            InkWell(
              key: Key('warmup-${w.id}'),
              borderRadius: BorderRadius.circular(10),
              onTap: () => ref.read(warmupProvider.notifier).toggle(w.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
                child: Row(
                  children: [
                    Icon(
                      done.contains('$today:${w.id}')
                          ? LucideIcons.circleCheck
                          : LucideIcons.circle,
                      size: 20,
                      color: done.contains('$today:${w.id}')
                          ? p.accentText
                          : p.muted,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            w.label,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            w.detail,
                            style: TextStyle(color: p.muted, fontSize: 12),
                          ),
                        ],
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

/// « Focus technique du jour » : un repère de forme de l'étape en cours.
class TechniqueFocusCard extends ConsumerWidget {
  const TechniqueFocusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final program = ref.watch(programProvider);
    final progress = ref.watch(skillProgressProvider);
    final goal = ref.watch(activeProfileProvider)?.goal.skillId ?? '';
    final focus = techniqueFocus(program, progress, goal, clock.now());
    if (focus == null) return const SizedBox.shrink();
    final style = SkillStyle.of(focus.skill.id);
    return AppCard(
      key: const Key('technique-focus'),
      onTap: () => context.go('${Routes.skills}/${focus.skill.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: SectionLabel('Focus technique du jour')),
              Pill(focus.step.name, color: style.color),
            ],
          ),
          Text(
            '« ${focus.cue} »',
            style: displayStyle(
              26,
              color: p.text,
              weight: FontWeight.w600,
              height: 1.12,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(LucideIcons.flag, size: 14, color: style.color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pour passer : ${focus.guide.criterion}',
                  style: TextStyle(color: p.muted, fontSize: 13),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Intermédiaire ─────────────────────────

/// Préparation à la figure cible + tempo et repos conseillés pour l'étape en
/// cours, avec raccourci vers le chrono de repos.
class ReadinessCard extends ConsumerWidget {
  const ReadinessCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final program = ref.watch(programProvider);
    final progress = ref.watch(skillProgressProvider);
    final days = ref.watch(allDaysProvider);
    final goalId = ref.watch(activeProfileProvider)?.goal.skillId ?? '';
    final open = program.skills
        .where((s) => s.steps.isNotEmpty && !progress.isMastered(s))
        .toList();
    if (open.isEmpty) return const SizedBox.shrink();
    final skill = open.where((s) => s.id == goalId).firstOrNull ?? open.first;
    final step = skill.steps[progress.currentIndex(skill)];
    final guide = guideFor(step);
    final ready = skillReadiness(skill, progress, days, clock.now());
    final style = SkillStyle.of(skill.id);
    return AppCard(
      key: const Key('readiness-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: SectionLabel('Préparation')),
              Pill(skill.name, color: style.color),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${(ready * 100).round()} %',
                style: displayStyle(44, color: p.text, height: 1),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'prêt pour ${skill.steps.last.name}',
                    style: TextStyle(color: p.muted, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SlimBar(value: ready, color: style.color),
          const SizedBox(height: 14),
          Text(
            'Étape en cours : ${step.name}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Tempo : ${guide.tempo}',
            style: TextStyle(color: p.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            child: OutlinedButton.icon(
              key: const Key('start-rest'),
              onPressed: () {
                ref
                    .read(timerProvider.notifier)
                    .setRestSeconds(guide.restSeconds);
                context.go(Routes.timer);
              },
              icon: const Icon(LucideIcons.timer, size: 18),
              label: Text('Repos conseillé : ${guide.restLabel}'),
            ),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────── Avancé ────────────────────────────

/// Surcharge progressive : volume de la semaine vs moyenne des 4 dernières,
/// et défi de volume (+5 %).
class OverloadCard extends ConsumerWidget {
  const OverloadCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final program = ref.watch(programProvider);
    final days = ref.watch(allDaysProvider);
    final o = overloadOf(days, program, clock.now());
    final change = o.change;
    return AppCard(
      key: const Key('overload-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Surcharge progressive'),
          if (o.challenge == null)
            Text(
              'Encore 4 semaines d\'historique pour calculer ta moyenne et '
              'ton défi de volume.',
              style: TextStyle(color: p.muted, fontSize: 13),
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${o.thisWeek}',
                  style: displayStyle(40, color: p.text, height: 1),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    '/ ${o.challenge} reps · défi +5 %',
                    style: TextStyle(color: p.muted, fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SlimBar(value: o.challengeRatio, color: p.accent),
            if (change != null) ...[
              const SizedBox(height: 8),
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
                  Expanded(
                    child: Text(
                      '${change >= 0 ? '+' : ''}${change.round()} % vs moyenne '
                      '4 semaines (${o.average.round()} reps)',
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Records à portée de main aujourd'hui (n'apparaît que s'il y en a).
class PrWatchCard extends ConsumerWidget {
  const PrWatchCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final program = ref.watch(programProvider);
    final log = ref.watch(todayProvider);
    final base = ref.watch(recordBaselineProvider);
    final near = prNearToday(program, log, base).take(3).toList();
    if (near.isEmpty) return const SizedBox.shrink();
    return AppCard(
      key: const Key('pr-watch'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.trophy, size: 18, color: p.warning),
              const SizedBox(width: 8),
              Text(
                'RECORD À PORTÉE',
                style: displayStyle(20, color: p.text, letterSpacing: 1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final n in near)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                '${n.exercise.name} : encore ${n.remaining} reps pour battre '
                '${n.best}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }
}
