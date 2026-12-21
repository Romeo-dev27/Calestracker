import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../program/domain/program.dart';
import '../../equipment/domain/exercise_substitutions.dart';
import '../../equipment/presentation/adaptation_widgets.dart';
import '../domain/skill_guides.dart';
import 'form_illustrations/form_illustration.dart';

enum StepStatus { done, current, locked }

/// Carte pédagogique d'une étape (niveau Débutant) : schéma de la posture,
/// forme juste en 3 points, erreur fréquente, critère de passage et actions.
class StepGuideCard extends StatelessWidget {
  const StepGuideCard({
    super.key,
    required this.step,
    required this.index,
    required this.status,
    required this.color,
    this.onTest,
    this.onMaster,
    this.adaptation,
  });

  final ProgressionStep step;
  final int index;
  final StepStatus status;
  final Color color;

  /// « Tester cette posture » : ouvre le Timer en mode Hold.
  final VoidCallback? onTest;

  /// « Marquer comme maîtrisé » : valide l'étape en cours.
  final VoidCallback? onMaster;

  /// Variante active quand le matériel du profil ne permet pas l'étape telle
  /// quelle : même étape (même progression), autre mouvement affiché.
  final GearAdaptation? adaptation;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final guide = guideFor(step);
    final current = status == StepStatus.current;
    final (icon, tone, label) = switch (status) {
      StepStatus.done => (LucideIcons.circleCheck, p.accentText, 'Maîtrisée'),
      StepStatus.current => (LucideIcons.circleDot, color, 'En cours'),
      StepStatus.locked => (LucideIcons.lock, p.muted, 'À venir'),
    };
    return AppCard(
      key: Key('step-guide-${step.id}'),
      glow: current ? color : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: tone),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${index + 1}. ${step.name}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: status == StepStatus.locked ? p.muted : p.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Pill(label, color: tone),
            ],
          ),
          const SizedBox(height: 12),
          if (adaptation != null) ...[
            AdaptationNote(adaptation: adaptation!, choiceKey: step.id),
            const SizedBox(height: 6),
            Text(
              'Variante : ${adaptation!.variant.name} — ${adaptation!.variant.cue}',
              key: Key('variant-info-${step.id}'),
              style: TextStyle(color: p.muted, fontSize: 13, height: 1.3),
            ),
            const SizedBox(height: 12),
          ],
          if ((adaptation?.pose ?? guide.pose) != null) ...[
            FormIllustration(
              pose: (adaptation?.pose ?? guide.pose)!,
              semanticLabel:
                  'Schéma de la posture : ${adaptation?.variant.name ?? step.name}',
            ),
            const SizedBox(height: 14),
          ],
          const _Heading('Forme juste'),
          for (final c in guide.cues)
            _Line(icon: LucideIcons.check, color: p.accentText, text: c),
          const SizedBox(height: 10),
          const _Heading('Erreur fréquente'),
          _Line(
            icon: LucideIcons.triangleAlert,
            color: p.warning,
            text: guide.mistake,
          ),
          const SizedBox(height: 10),
          const _Heading('Pour passer à la suite'),
          _Line(
            icon: LucideIcons.flag,
            color: color,
            text: guide.criterion,
            bold: true,
          ),
          if (current) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (guide.isHold)
                  SizedBox(
                    height: 46,
                    child: FilledButton.icon(
                      key: Key('test-posture-${step.id}'),
                      onPressed: onTest,
                      icon: const Icon(LucideIcons.timer, size: 18),
                      label: const Text('Tester cette posture'),
                    ),
                  ),
                SizedBox(
                  height: 46,
                  child: guide.isHold
                      ? OutlinedButton.icon(
                          key: Key('master-${step.id}'),
                          onPressed: onMaster,
                          icon: const Icon(LucideIcons.check, size: 18),
                          label: const Text('Marquer comme maîtrisé'),
                        )
                      : FilledButton.icon(
                          key: Key('master-${step.id}'),
                          onPressed: onMaster,
                          icon: const Icon(LucideIcons.check, size: 18),
                          label: const Text('Marquer comme maîtrisé'),
                        ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
        color: context.pal.muted,
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.color,
    required this.text,
    this.bold = false,
  });
  final IconData icon;
  final Color color;
  final String text;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              height: 1.3,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}
