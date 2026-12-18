import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../stats/domain/stats.dart';
import '../../stats/presentation/stats_providers.dart';
import '../../today/presentation/today_providers.dart';
import '../domain/records.dart';

/// Records personnels (meilleur jour par exercice, meilleurs holds).
class RecordsCard extends ConsumerWidget {
  const RecordsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final records = computeRecords(
      ref.watch(allDaysProvider),
      ref.watch(programProvider),
    );
    return AppCard(
      key: const Key('records-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.trophy, size: 18, color: p.warning),
              const SizedBox(width: 8),
              Text(
                'RECORDS PERSONNELS',
                style: displayStyle(22, color: p.text, letterSpacing: 1),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (records.isEmpty)
            Text(
              'Aucun record pour l\'instant. Valide des reps ou lance un Hold : '
              'ils s\'afficheront ici, et un badge PR s\'allumera dès que tu en bats un.',
              style: TextStyle(color: p.muted),
            )
          else
            for (final r in records)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        r.label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      _shortDate(r.date),
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${r.value}${r.unit == 's' ? ' s' : ''}',
                      style: displayStyle(24, color: p.accentText),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

String _shortDate(String key) {
  final d = dateFromKey(key);
  return '${d.day} ${frMonthShort(d.month)}';
}

/// Jalons à débloquer, avec leur progression.
class MilestonesCard extends ConsumerWidget {
  const MilestonesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final list = computeMilestones(
      ref.watch(allDaysProvider),
      ref.watch(programProvider),
      ref.watch(streakProvider),
    );
    final got = list.where((m) => m.achieved).length;
    return AppCard(
      key: const Key('milestones-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'JALONS',
                  style: displayStyle(22, color: p.text, letterSpacing: 1),
                ),
              ),
              Pill('$got / ${list.length}', color: p.accentText),
            ],
          ),
          const SizedBox(height: 10),
          for (final m in list)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(
                    m.achieved ? LucideIcons.badgeCheck : LucideIcons.lock,
                    size: 20,
                    color: m.achieved ? p.warning : p.muted,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: m.achieved ? p.text : p.muted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SlimBar(
                          value: m.ratio,
                          color: m.achieved ? p.warning : p.accent,
                          height: 4,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${m.current > m.target ? m.target : m.current}/${m.target}',
                    style: TextStyle(
                      color: p.muted,
                      fontSize: 12,
                      fontFeatures: tabular,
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
