import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../program/domain/program.dart';
import '../../equipment/domain/exercise_substitutions.dart';
import '../domain/skill_guides.dart';
import 'form_illustrations/form_illustration.dart';

/// Niveau Intermédiaire : indicateurs de tempo / repos conseillés toujours
/// visibles, et rappel de forme repliable (accordéon discret).
class FormReminder extends StatefulWidget {
  const FormReminder({
    super.key,
    required this.step,
    required this.color,
    this.adaptation,
  });

  final ProgressionStep step;
  final Color color;

  /// Variante active : son schéma remplace celui de l'étape standard.
  final GearAdaptation? adaptation;

  @override
  State<FormReminder> createState() => _FormReminderState();
}

class _FormReminderState extends State<FormReminder> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final guide = guideFor(widget.step);
    final id = widget.step.id;
    return Padding(
      padding: const EdgeInsets.only(left: 36, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Pill(
                'Repos ${guide.restLabel}',
                color: widget.color,
                icon: LucideIcons.timer,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.gauge, size: 13, color: p.muted),
                  const SizedBox(width: 4),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220),
                    child: Text(
                      guide.tempo,
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
          InkWell(
            key: Key('form-reminder-$id'),
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.listChecks, size: 16, color: p.accentText),
                  const SizedBox(width: 6),
                  Text(
                    'Rappels de forme',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.accentText,
                    ),
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      LucideIcons.chevronDown,
                      size: 16,
                      color: p.accentText,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _open
                ? Padding(
                    key: Key('form-reminder-body-$id'),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if ((widget.adaptation?.pose ?? guide.pose) !=
                            null) ...[
                          FormIllustration(
                            pose: (widget.adaptation?.pose ?? guide.pose)!,
                            height: 130,
                            semanticLabel:
                                'Schéma de la posture : ${widget.adaptation?.variant.name ?? widget.step.name}',
                          ),
                          const SizedBox(height: 8),
                        ],
                        for (final c in guide.cues)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  LucideIcons.check,
                                  size: 14,
                                  color: p.accentText,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    c,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              LucideIcons.triangleAlert,
                              size: 14,
                              color: p.warning,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                guide.mistake,
                                style: TextStyle(color: p.muted, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}
