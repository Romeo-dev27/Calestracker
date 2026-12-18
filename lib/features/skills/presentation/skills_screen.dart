import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../today/presentation/today_providers.dart';
import 'skills_providers.dart';

class SkillsScreen extends ConsumerWidget {
  const SkillsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final program = ref.watch(programProvider);
    final progress = ref.watch(skillProgressProvider);
    final theme = Theme.of(context);
    final p = context.pal;
    return PageBody(
      title: 'Skills',
      subtitle: 'Ton arbre de progression, figure par figure',
      children: [
        Bento(
          maxColumns: 2,
          items: [
            for (final skill in program.skills)
              BentoItem(() {
                final style = SkillStyle.of(skill.id);
                final idx = progress.currentIndex(skill);
                final ratio = skill.steps.isEmpty
                    ? 0.0
                    : idx / skill.steps.length;
                final mastered = progress.isMastered(skill);
                return AppCard(
                  key: Key('skill-${skill.id}'),
                  glow: mastered ? p.accent : null,
                  onTap: () => context.go('${Routes.skills}/${skill.id}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Pill(style.badge, color: style.color),
                          const Spacer(),
                          Text(
                            '${(ratio * 100).round()} %',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: style.color,
                              fontFeatures: tabular,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            LucideIcons.chevronRight,
                            size: 18,
                            color: p.muted,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(skill.name, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 6),
                      Text(
                        mastered
                            ? 'Figure maîtrisée'
                            : skill.steps.isEmpty
                            ? 'Aucune étape : ajoute-en dans Plus › Programme'
                            : 'Étape actuelle : ${skill.steps[idx].name}',
                        style: TextStyle(color: p.muted),
                      ),
                      const SizedBox(height: 14),
                      SlimBar(value: ratio, color: style.color, height: 7),
                      const SizedBox(height: 8),
                      Text(
                        '$idx / ${skill.steps.length} étapes validées',
                        style: TextStyle(
                          color: p.muted,
                          fontSize: 12,
                          fontFeatures: tabular,
                        ),
                      ),
                    ],
                  ),
                );
              }()),
          ],
        ),
      ],
    );
  }
}
