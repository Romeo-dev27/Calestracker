import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../today/presentation/today_providers.dart';
import 'skills_providers.dart';

class SkillsScreen extends ConsumerWidget {
  const SkillsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final program = ref.watch(programProvider);
    final progress = ref.watch(skillProgressProvider);
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text('Skills', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        for (final skill in program.skills) ...[
          Card(
            child: InkWell(
              key: Key('skill-${skill.id}'),
              borderRadius: BorderRadius.circular(16),
              onTap: () => context.go('${Routes.skills}/${skill.id}'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            skill.name,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        const Icon(
                          LucideIcons.chevronRight,
                          size: 18,
                          color: AppColors.textMuted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      progress.isMastered(skill)
                          ? 'Figure maîtrisée'
                          : 'Étape actuelle : ${skill.steps[progress.currentIndex(skill)].name}',
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: skill.steps.isEmpty
                            ? 0
                            : progress.currentIndex(skill) / skill.steps.length,
                        minHeight: 6,
                        backgroundColor: AppColors.surfaceHigh,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${progress.currentIndex(skill)} / ${skill.steps.length} étapes validées',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
