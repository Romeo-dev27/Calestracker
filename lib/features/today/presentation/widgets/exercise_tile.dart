import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/ui.dart';
import '../../../equipment/domain/exercise_substitutions.dart';
import '../../../equipment/presentation/adaptation_widgets.dart';
import '../../../program/domain/program.dart';
import '../../domain/coach.dart';

/// Un exercice : compteur, mini-barre, boutons +1 / +5 / +10 et bouton −.
/// Quand l'objectif est atteint : vibration + onde de choc braise.
class ExerciseTile extends StatefulWidget {
  const ExerciseTile({
    super.key,
    required this.exercise,
    required this.reps,
    required this.onAdd,
    required this.color,
    this.isRecord = false,
    this.adaptation,
    this.bonus,
  });

  final Exercise exercise;
  final int reps;
  final Color color;
  final bool isRecord;
  final void Function(int delta) onAdd;

  /// Variante active (matériel manquant) : la progression reste celle de
  /// [exercise] ; seuls le nom, le schéma et la sécurité changent.
  final GearAdaptation? adaptation;

  /// Bonus facultatif (haltères / lest) quand l'exercice standard est possible.
  final Bonus? bonus;

  @override
  State<ExerciseTile> createState() => _ExerciseTileState();
}

class _ExerciseTileState extends State<ExerciseTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );

  bool get _done => widget.reps >= widget.exercise.dailyTarget;

  @override
  void didUpdateWidget(ExerciseTile old) {
    super.didUpdateWidget(old);
    final wasDone = old.reps >= old.exercise.dailyTarget;
    if (!wasDone && _done) {
      HapticFeedback.heavyImpact();
      _pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _tap(int delta) {
    HapticFeedback.selectionClick();
    widget.onAdd(delta);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final ex = widget.exercise;
    final reps = widget.reps;
    final color = widget.color;
    final done = _done;
    final ratio = reps / ex.dailyTarget;
    final barColor = done ? p.accent : color;
    final line = CoachLine(
      exercise: ex,
      remaining: math.max(0, ex.dailyTarget - reps),
      setSize: setSizeFor(ex.dailyTarget),
    );
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (_, __) {
                final t = Curves.easeOutCubic.transform(_pulse.value);
                if (_pulse.isDismissed) return const SizedBox.shrink();
                return Opacity(
                  opacity: (1 - t).clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: 1 + 0.07 * t,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.accent, width: 2.5),
                        boxShadow: [
                          BoxShadow(
                            color: p.accent.withValues(alpha: 0.5),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (done) ...[
                    Icon(
                      LucideIcons.circleCheck,
                      size: 18,
                      color: p.accentText,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      widget.adaptation?.variant.name ?? ex.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  if (widget.isRecord) ...[
                    const SizedBox(width: 8),
                    Pill('PR', color: p.warning, icon: LucideIcons.trophy),
                  ] else if (ex.isProgression) ...[
                    const SizedBox(width: 8),
                    Pill('Prog.', color: color),
                  ],
                  const Spacer(),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    transitionBuilder: (c, a) => ScaleTransition(
                      scale: Tween(begin: 0.8, end: 1.0).animate(a),
                      child: FadeTransition(opacity: a, child: c),
                    ),
                    child: Text(
                      '$reps / ${ex.dailyTarget}',
                      key: ValueKey(reps),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFeatures: tabular,
                        color: done ? p.accentText : p.muted,
                      ),
                    ),
                  ),
                ],
              ),
              if (widget.adaptation != null) ...[
                const SizedBox(height: 6),
                AdaptationNote(
                  adaptation: widget.adaptation!,
                  choiceKey: ex.id,
                ),
              ] else if (widget.bonus != null && !done) ...[
                const SizedBox(height: 6),
                BonusLine(widget.bonus!),
              ],
              const SizedBox(height: 8),
              SlimBar(value: ratio, color: barColor, height: 6),
              if (!done) ...[
                const SizedBox(height: 6),
                Text(
                  'Reste ${line.plan}',
                  key: const Key('coach-hint'),
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final n in const [1, 5, 10]) ...[
                    Expanded(
                      child: PressScale(
                        onTap: () => _tap(n),
                        child: Container(
                          height: 50, // zone de toucher confortable
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: done
                                ? p.surfaceHigh
                                : color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: color.withValues(alpha: done ? 0.1 : 0.32),
                            ),
                          ),
                          child: Text(
                            '+$n',
                            style: displayStyle(24, color: p.text),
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
        ),
      ],
    );
  }
}
