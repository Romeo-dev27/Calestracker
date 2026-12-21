import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../skills/widgets/form_illustrations/form_illustration.dart';
import '../domain/exercise_substitutions.dart';
import 'equipment_providers.dart';

/// Une ligne de sécurité discrète (mobilier de la maison).
class SafetyLine extends StatelessWidget {
  const SafetyLine(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(LucideIcons.triangleAlert, size: 13, color: p.warning),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            key: const Key('safety-line'),
            style: TextStyle(color: p.muted, fontSize: 12, height: 1.3),
          ),
        ),
      ],
    );
  }
}

/// Badge « Adapté · Sans barre à dips », bouton « Changer de variante » et
/// micro-alerte de sécurité. [choiceKey] : exercice (ou étape) concerné.
class AdaptationNote extends ConsumerWidget {
  const AdaptationNote({
    super.key,
    required this.adaptation,
    required this.choiceKey,
    this.showSafety = true,
  });

  final GearAdaptation adaptation;
  final String choiceKey;
  final bool showSafety;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final safety = adaptation.safety;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Pill(
              adaptation.badge,
              key: const Key('adapted-badge'),
              color: p.accentText,
              icon: LucideIcons.repeat2,
            ),
            if (adaptation.hasChoice)
              TextButton(
                key: Key('change-variant-$choiceKey'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () => showVariantSheet(
                  context,
                  adaptation: adaptation,
                  choiceKey: choiceKey,
                ),
                child: const Text('Changer de variante'),
              ),
          ],
        ),
        if (showSafety && safety != null) ...[
          const SizedBox(height: 4),
          SafetyLine(safety),
        ],
      ],
    );
  }
}

/// Feuille du bas : choisir soi-même un autre substitut compatible.
Future<void> showVariantSheet(
  BuildContext context, {
  required GearAdaptation adaptation,
  required String choiceKey,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: context.pal.surface,
    builder: (ctx) =>
        _VariantSheet(adaptation: adaptation, choiceKey: choiceKey),
  );
}

class _VariantSheet extends ConsumerWidget {
  const _VariantSheet({required this.adaptation, required this.choiceKey});

  final GearAdaptation adaptation;
  final String choiceKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final current = ref.watch(
      equipmentProvider.select((c) => c.choices[choiceKey]),
    );
    final activeId = adaptation.options.any((v) => v.id == current)
        ? current
        : adaptation.options.first.id;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'CHOISIR UNE VARIANTE',
              style: displayStyle(26, color: p.text),
            ),
            const SizedBox(height: 4),
            Text(
              adaptation.reason,
              style: TextStyle(color: p.muted, fontSize: 13),
            ),
            const SizedBox(height: 12),
            for (final v in adaptation.options)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: v.id == activeId ? p.accentSoft : p.surfaceHigh,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    key: Key('variant-${v.id}'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref
                          .read(equipmentProvider.notifier)
                          .choose(choiceKey, v.id);
                      Navigator.of(context).pop();
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  v.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (v.id == activeId)
                                Icon(
                                  LucideIcons.circleCheck,
                                  size: 20,
                                  color: p.accentText,
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            v.cue,
                            style: TextStyle(
                              color: p.muted,
                              fontSize: 12,
                              height: 1.3,
                            ),
                          ),
                          if (v.pose != null) ...[
                            const SizedBox(height: 8),
                            FormIllustration(
                              pose: v.pose!,
                              height: 120,
                              semanticLabel: 'Schéma : ${v.name}',
                            ),
                          ],
                          if (v.safety != null) ...[
                            const SizedBox(height: 8),
                            SafetyLine(v.safety!),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Ligne « Bonus optionnel » (haltères / lest) sous un exercice standard.
class BonusLine extends StatelessWidget {
  const BonusLine(this.bonus, {super.key});
  final Bonus bonus;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(
      children: [
        Icon(LucideIcons.dumbbell, size: 13, color: p.muted),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Bonus optionnel · ${bonus.label}',
            key: const Key('bonus-line'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: p.muted, fontSize: 12),
          ),
        ),
      ],
    );
  }
}
