import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/ui.dart';
import '../../../program/domain/program.dart';

/// Un exercice : compteur, mini-barre, boutons +1 / +5 / +10 et bouton −.
class ExerciseTile extends StatelessWidget {
  const ExerciseTile({
    super.key,
    required this.exercise,
    required this.reps,
    required this.onAdd,
    required this.color,
  });

  final Exercise exercise;
  final int reps;
  final Color color;
  final void Function(int delta) onAdd;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final done = reps >= exercise.dailyTarget;
    final ratio = reps / exercise.dailyTarget;
    final barColor = done ? p.accent : color;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (done) ...[
                Icon(LucideIcons.circleCheck, size: 18, color: p.accentText),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  exercise.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              if (exercise.isProgression) ...[
                const SizedBox(width: 8),
                Pill('Progression', color: color),
              ],
              const Spacer(),
              Text(
                '$reps / ${exercise.dailyTarget}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontFeatures: tabular,
                  color: done ? p.accentText : p.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SlimBar(value: ratio, color: barColor, height: 6),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final n in const [1, 5, 10]) ...[
                Expanded(
                  child: PressScale(
                    onTap: () => _tap(n),
                    child: Container(
                      height: 48, // zone de toucher confortable
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: done
                            ? p.surfaceHigh
                            : color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: color.withValues(alpha: done ? 0.1 : 0.3),
                        ),
                      ),
                      child: Text(
                        '+$n',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          fontFeatures: tabular,
                          color: p.text,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              SizedBox(
                width: 44,
                height: 44,
                child: IconButton(
                  tooltip: 'Retirer 1',
                  onPressed: reps > 0 ? () => _tap(-1) : null,
                  icon: Icon(LucideIcons.minus, size: 18, color: p.muted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _tap(int delta) {
    HapticFeedback.selectionClick();
    onAdd(delta);
  }
}
