import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../program/domain/program.dart';

/// Une ligne d'exercice : compteur, barre et boutons +1 / +5 / +10.
class ExerciseTile extends StatelessWidget {
  const ExerciseTile({
    super.key,
    required this.exercise,
    required this.reps,
    required this.onAdd,
  });

  final Exercise exercise;
  final int reps;
  final void Function(int delta) onAdd;

  @override
  Widget build(BuildContext context) {
    final done = reps >= exercise.dailyTarget;
    final ratio = (reps / exercise.dailyTarget).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  exercise.name,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              Text(
                '$reps / ${exercise.dailyTarget}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: done ? AppColors.accent : AppColors.textMuted,
                ),
              ),
              IconButton(
                tooltip: 'Retirer 1',
                visualDensity: VisualDensity.compact,
                onPressed: reps > 0 ? () => _tap(-1) : null,
                icon: const Icon(Icons.remove, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: ratio),
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              builder: (_, v, __) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                backgroundColor: AppColors.surfaceHigh,
                color: done ? AppColors.accent : AppColors.textMuted,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final n in const [1, 5, 10]) ...[
                Expanded(
                  child: SizedBox(
                    height: 48, // zone de toucher confortable à une main
                    child: FilledButton.tonal(
                      onPressed: () => _tap(n),
                      child: Text(
                        '+$n',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                if (n != 10) const SizedBox(width: 8),
              ],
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
