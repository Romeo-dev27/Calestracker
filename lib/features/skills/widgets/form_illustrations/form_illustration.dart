import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import 'pose_painter.dart';
import 'pose_spec.dart';

export 'pose_spec.dart' show PoseId;

/// Schéma vectoriel d'une posture : silhouette anatomique de profil sur deux
/// plans, matériel (barre / sol / mur) et repères biomécaniques (alignement,
/// articulation clé, force, erreur fréquente). Suit le thème clair / sombre.
class FormIllustration extends StatelessWidget {
  const FormIllustration({
    super.key,
    required this.pose,
    this.height = 160,
    this.semanticLabel,
  });

  final PoseId pose;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final card = p.surfaceHigh.withValues(alpha: p.isDark ? 0.55 : 0.7);
    // Couleur réelle perçue du fond de la carte (utilisée pour détourer).
    final backdrop = Color.alphaBlend(card, p.surface);
    return Semantics(
      image: true,
      label: semanticLabel ?? 'Schéma de la posture',
      child: ExcludeSemantics(
        child: Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(14),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: CustomPaint(
              painter: PosePainter(
                spec: kPoses[pose]!,
                body: p.text,
                scene: p.muted,
                cue: p.accent,
                danger: p.danger,
                backdrop: backdrop,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
