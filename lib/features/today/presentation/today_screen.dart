import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/ui.dart';
import '../../coach/presentation/overload_pill.dart';
import '../../equipment/domain/exercise_substitutions.dart';
import '../../equipment/presentation/equipment_providers.dart';
import '../../equipment/presentation/gear_switch_card.dart';
import '../../workout/presentation/workout_player_screen.dart';
import '../../program/domain/program.dart';
import '../../program/domain/program_mode.dart';
import '../../program/presentation/program_mode_providers.dart';
import '../../stats/domain/stats.dart';
import '../../stats/presentation/stats_providers.dart';
import '../../profile/domain/profile.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../profile/presentation/profile_switcher.dart';
import 'today_providers.dart';
import 'widgets/exercise_tile.dart';
import 'widgets/level_cards.dart';
import 'widgets/today_side.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final program = ref.watch(todayPlanProvider);
    final mode = ref.watch(programModeProvider);
    final log = ref.watch(todayProvider);
    final records = ref.watch(todayRecordsProvider);
    final profile = ref.watch(activeProfileProvider);
    final notifier = ref.read(todayProvider.notifier);
    final date = dateFromKey(log.date);
    final wide = isWide(context);
    final level = ref.watch(levelProvider);
    final resolver = ref.watch(adaptationResolverProvider);

    final banner = clock.now().weekday == DateTime.friday
        ? <Widget>[
            AppCard(
              key: const Key('friday-banner'),
              padding: const EdgeInsets.all(16),
              glow: context.pal.accent,
              onTap: () {
                ref.read(statsTabProvider.notifier).select(1);
                context.go(Routes.stats);
              },
              child: Row(
                children: [
                  Icon(
                    LucideIcons.clipboardCheck,
                    color: context.pal.accentText,
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'C\'est vendredi : Weekly Review',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text('Fais le bilan de ta semaine.'),
                      ],
                    ),
                  ),
                  const Icon(LucideIcons.chevronRight),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ]
        : const <Widget>[];

    final skills = Bento(
      items: [
        for (var i = 0; i < program.skills.length; i++)
          BentoItem(
            _SkillCard(
              skill: program.skills[i],
              repsOf: log.repsOf,
              records: records,
              onAdd: notifier.addReps,
              resolver: resolver,
            ),
            weight: 0.7 + 1.1 * program.skills[i].exercises.length,
          ),
        BentoItem(
          _DisciplineCard(
            program: program,
            checked: log.discipline,
            onToggle: notifier.toggleDiscipline,
          ),
          weight: 0.7 + 0.6 * program.discipline.length,
        ),
      ],
    );

    Widget main() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HeroCard(progress: log.progressOn(program), name: profile?.name),
        const SizedBox(height: 16),
        const OverloadSuggestionPill(),
        SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            key: const Key('start-workout'),
            onPressed: () => openWorkoutPlayer(context),
            icon: const Icon(LucideIcons.play, size: 18),
            label: const Text('Lancer la séance'),
          ),
        ),
        const SizedBox(height: 16),
        const GearSwitchCard(),
        const SizedBox(height: 16),
        if (level == Level.beginner) ...const [
          WarmupCard(),
          SizedBox(height: 16),
          TechniqueFocusCard(),
          SizedBox(height: 16),
        ],
        const CoachCard(),
        const SizedBox(height: 16),
        skills,
      ],
    );

    final sideCards = <Widget>[
      const TodayRecordsCard(),
      if (level == Level.advanced) const PrWatchCard(),
      if (level == Level.intermediate) const ReadinessCard(),
      const WeekStripCard(),
      const NextGoalCard(),
      if (level == Level.advanced) const OverloadCard(),
      if (level != Level.beginner) const VolumeCard(),
      const FocusCard(),
    ];

    return PageBody(
      title: 'Aujourd\'hui',
      subtitle: frDate(date),
      trailing: wide
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandMark(size: 44),
                const SizedBox(width: 10),
                _ProfileChip(profile: profile),
              ],
            ),
      children: [
        if (mode == ProgramMode.structured) ...[
          _PlanBanner(
            day: ProgramPlan.dayOf(
              clock.now().weekday,
              ref.watch(programProvider),
            ),
          ),
          const SizedBox(height: 16),
        ],
        ...banner,
        LayoutBuilder(
          builder: (context, c) {
            if (c.maxWidth >= 880) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: main()),
                  const SizedBox(width: 20),
                  SizedBox(
                    width: 320,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final w in sideCards) ...[
                          w,
                          if (w is! TodayRecordsCard)
                            const SizedBox(height: 16),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                main(),
                const SizedBox(height: 16),
                for (final w in sideCards) ...[
                  w,
                  if (w is! TodayRecordsCard) const SizedBox(height: 16),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Avatar du profil actif en haut de l'écran (mobile) : ouvre le sélecteur.
class _ProfileChip extends StatelessWidget {
  const _ProfileChip({required this.profile});
  final Profile? profile;

  @override
  Widget build(BuildContext context) {
    final profile = this.profile;
    if (profile == null) return const SizedBox.shrink();
    return Semantics(
      button: true,
      label: 'Profil ${profile.name}',
      child: GestureDetector(
        key: const Key('profile-chip'),
        onTap: () => showProfileSwitcher(context),
        child: ProfileAvatar(
          initial: profile.initial,
          color: profile.color,
          size: 44,
        ),
      ),
    );
  }
}

/// Anneau hero : % du jour, streak et temps restant avant minuit.
class _HeroCard extends ConsumerWidget {
  const _HeroCard({required this.progress, this.name});

  final double progress;
  final String? name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final streak = ref.watch(streakProvider).current;
    final now = clock.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    final left = midnight.difference(now);
    final pct = (progress * 100).round();
    final done = pct >= 100;
    return AppCard(
      hero: true,
      glow: done ? p.accent : null,
      child: LayoutBuilder(
        builder: (context, c) => Row(
          children: [
            ProgressRing(
              value: progress,
              size: (c.maxWidth * 0.5).clamp(110.0, 160.0),
              stroke: 13,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$pct %',
                    key: const Key('hero-pct'),
                    style: displayStyle(48, color: p.text, height: 0.95),
                  ),
                  Text(
                    'du jour',
                    style: TextStyle(color: p.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (name != null && name!.isNotEmpty) ...[
                    Text(
                      done
                          ? 'JOURNÉE VALIDÉE, ${name!.toUpperCase()}.'
                          : 'ON Y VA, ${name!.toUpperCase()}.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: displayStyle(24, color: p.accentText, height: 1.0),
                    ),
                    const SizedBox(height: 14),
                  ],
                  _Fact(
                    icon: LucideIcons.flame,
                    color: p.warning,
                    value: '$streak ${streak > 1 ? 'jours' : 'jour'}',
                    label: 'Streak actuel',
                  ),
                  const SizedBox(height: 14),
                  _Fact(
                    icon: LucideIcons.hourglass,
                    color: p.muted,
                    value: '${left.inHours} h ${left.inMinutes % 60} min',
                    label: 'Avant minuit',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    fontFeatures: tabular,
                  ),
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.pal.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Carte d'un Skill : badge, exercices et boutons de saisie rapide.
class _SkillCard extends StatelessWidget {
  const _SkillCard({
    required this.skill,
    required this.repsOf,
    required this.onAdd,
    required this.records,
    required this.resolver,
  });

  final AdaptationResolver resolver;
  final Skill skill;
  final Set<String> records;
  final int Function(String exerciseId) repsOf;
  final void Function(String exerciseId, int delta) onAdd;

  @override
  Widget build(BuildContext context) {
    final style = SkillStyle.of(skill.id);
    final allDone = skill.exercises.every((e) => repsOf(e.id) >= e.dailyTarget);
    return AppCard(
      glow: allDone ? context.pal.accent : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  skill.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 8),
              Pill(style.badge, color: style.color),
            ],
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < skill.exercises.length; i++) ...[
            if (i > 0) Divider(height: 1, color: context.pal.border),
            ExerciseTile(
              exercise: skill.exercises[i],
              reps: repsOf(skill.exercises[i].id),
              color: style.color,
              isRecord: records.contains(skill.exercises[i].id),
              adaptation: resolver.exercise(skill.exercises[i]),
              bonus: resolver.bonusesOf(skill.exercises[i]).firstOrNull,
              onAdd: (d) => onAdd(skill.exercises[i].id, d),
            ),
          ],
        ],
      ),
    );
  }
}

class _DisciplineCard extends StatelessWidget {
  const _DisciplineCard({
    required this.program,
    required this.checked,
    required this.onToggle,
  });

  final Program program;
  final Set<String> checked;
  final void Function(String id) onToggle;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final count = program.discipline
        .where((d) => checked.contains(d.id))
        .length;
    final total = program.discipline.length;
    return AppCard(
      glow: total > 0 && count == total ? p.accent : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Discipline',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Pill('$count/$total validés', color: p.accentText),
            ],
          ),
          const SizedBox(height: 12),
          for (final d in program.discipline)
            _DisciplineChip(
              label: d.label,
              on: checked.contains(d.id),
              onTap: () => onToggle(d.id),
            ),
        ],
      ),
    );
  }
}

class _DisciplineChip extends StatelessWidget {
  const _DisciplineChip({
    required this.label,
    required this.on,
    required this.onTap,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        checked: on,
        label: label,
        child: PressScale(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: on ? p.accentSoft : p.surfaceHigh,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: on ? p.accent.withValues(alpha: 0.5) : p.border,
              ),
            ),
            child: Row(
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    on ? LucideIcons.circleCheck : LucideIcons.circle,
                    key: ValueKey(on),
                    size: 22,
                    color: on ? p.accentText : p.muted,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: on ? p.text : p.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Plan structuré : le thème du jour (ou le repos actif) en un coup d'œil.
class _PlanBanner extends StatelessWidget {
  const _PlanBanner({required this.day});

  final SplitDay day;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return AppCard(
      key: const Key('plan-banner'),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            day.isRest ? LucideIcons.moon : LucideIcons.calendarDays,
            color: p.accentText,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  day.title,
                  key: const Key('plan-day-title'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  day.isRest
                      ? (day.restHint ?? 'Repos actif')
                      : 'Plan structuré · ${day.exerciseIds.length} exercices',
                  style: TextStyle(color: p.muted, fontSize: 13),
                ),
              ],
            ),
          ),
          if (day.isRest)
            TextButton(
              key: const Key('plan-rest-hold'),
              onPressed: () => context.go(Routes.timer),
              child: const Text('Tenues'),
            ),
        ],
      ),
    );
  }
}
