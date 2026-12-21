import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../domain/badges.dart';
import 'badges_providers.dart';

IconData badgeIconData(BadgeIcon i) => switch (i) {
  BadgeIcon.flame => LucideIcons.flame,
  BadgeIcon.star => LucideIcons.star,
  BadgeIcon.dumbbell => LucideIcons.dumbbell,
  BadgeIcon.timer => LucideIcons.timer,
  BadgeIcon.calendar => LucideIcons.calendarCheck,
  BadgeIcon.trophy => LucideIcons.trophy,
  BadgeIcon.shield => LucideIcons.shieldCheck,
  BadgeIcon.target => LucideIcons.target,
};

/// Vitrine des badges (onglet Stats) : défi du mois + badges du profil.
class BadgesShowcase extends ConsumerWidget {
  const BadgesShowcase({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final badges = ref.watch(badgesProvider);
    final ledger = ref.watch(badgeLedgerProvider);
    final challenge = ref.watch(monthlyChallengeProvider);
    bool unlocked(BadgeStatus b) => b.earned || ledger.containsKey(b.id);
    final got = badges.where(unlocked).length;
    final challengeDone = challenge.done || ledger.containsKey(challenge.id);

    return AppCard(
      key: const Key('badges-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.award, size: 18, color: p.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'BADGES',
                  style: displayStyle(22, color: p.text, letterSpacing: 1),
                ),
              ),
              Pill('$got / ${badges.length}', color: p.accentText),
            ],
          ),
          const SizedBox(height: 12),
          // Défi mensuel.
          Container(
            key: const Key('monthly-challenge'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: challengeDone ? p.accentSoft : p.surfaceHigh,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: challengeDone
                    ? p.accent.withValues(alpha: 0.5)
                    : p.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      challengeDone
                          ? LucideIcons.badgeCheck
                          : LucideIcons.target,
                      size: 18,
                      color: challengeDone ? p.accentText : p.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        challenge.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      '${challenge.current > challenge.target ? challenge.target : challenge.current}/${challenge.target}',
                      style: TextStyle(
                        color: p.muted,
                        fontSize: 12,
                        fontFeatures: tabular,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  challenge.description,
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
                const SizedBox(height: 8),
                SlimBar(
                  value: challenge.ratio,
                  color: challengeDone ? p.warning : p.accent,
                  height: 4,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth >= 520 ? 4 : (c.maxWidth >= 300 ? 3 : 2);
              const gap = 10.0;
              final w = (c.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final b in badges)
                    SizedBox(
                      width: w,
                      child: _BadgeTile(badge: b, unlocked: unlocked(b)),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge, required this.unlocked});

  final BadgeStatus badge;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = unlocked ? p.warning : p.muted;
    return Tooltip(
      message: badge.description,
      child: Semantics(
        label:
            '${badge.title}, ${unlocked ? 'débloqué' : 'verrouillé'} : ${badge.description}',
        child: ExcludeSemantics(
          child: Container(
            key: Key('badge-${badge.id}'),
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
            decoration: BoxDecoration(
              color: p.surfaceHigh.withValues(alpha: unlocked ? 1 : 0.5),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: unlocked ? p.warning.withValues(alpha: 0.45) : p.border,
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.14),
                  ),
                  child: Icon(
                    unlocked ? badgeIconData(badge.icon) : LucideIcons.lock,
                    size: 18,
                    color: color,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  badge.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: unlocked ? p.text : p.muted,
                  ),
                ),
                const SizedBox(height: 6),
                if (!unlocked)
                  SlimBar(value: badge.ratio, color: p.accent, height: 3)
                else
                  const SizedBox(height: 3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
