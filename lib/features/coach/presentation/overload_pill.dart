import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import 'overload_providers.dart';

/// Suggestion discrète de surcharge progressive (écran Today). N'occupe
/// aucune place quand il n'y a rien à proposer.
class OverloadSuggestionPill extends ConsumerWidget {
  const OverloadSuggestionPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(overloadSuggestionProvider);
    final p = context.pal;
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      child: s == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: AppCard(
                key: const Key('overload-suggestion'),
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: p.accentSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            LucideIcons.trendingUp,
                            size: 16,
                            color: p.accentText,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.message,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                s.alternative,
                                style: TextStyle(color: p.muted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 4,
                      children: [
                        if (s.exercise.isProgression)
                          TextButton(
                            key: const Key('overload-skill'),
                            onPressed: () =>
                                context.go('${Routes.skills}/${s.skill.id}'),
                            child: const Text('Voir la figure'),
                          ),
                        TextButton(
                          key: const Key('overload-ignore'),
                          onPressed: () => ref
                              .read(overloadSnoozeProvider.notifier)
                              .snooze(s.exercise.id),
                          child: const Text('Ignorer'),
                        ),
                        FilledButton(
                          key: const Key('overload-accept'),
                          onPressed: () async {
                            HapticFeedback.mediumImpact();
                            await acceptOverload(ref, s);
                          },
                          child: Text('Accepter (+${s.increase})'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
