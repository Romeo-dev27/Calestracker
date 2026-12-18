import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../today/presentation/today_providers.dart';
import '../domain/timer_state.dart';
import 'timer_providers.dart';

class TimerScreen extends ConsumerWidget {
  const TimerScreen({super.key});

  static const _restPresets = [30, 60, 90, 120, 180];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(timerProvider);
    final n = ref.read(timerProvider.notifier);
    final theme = Theme.of(context);
    final isRest = s.mode == TimerMode.rest;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text('Timer', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        SegmentedButton<TimerMode>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: TimerMode.rest, label: Text('Repos')),
            ButtonSegment(value: TimerMode.hold, label: Text('Hold')),
          ],
          selected: {s.mode},
          onSelectionChanged: (v) => n.setMode(v.first),
        ),
        const SizedBox(height: 24),
        Center(
          child: SizedBox(
            width: 260,
            height: 260,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: isRest ? 1 - s.restRatio : 0,
                    strokeWidth: 8,
                    backgroundColor: AppColors.surfaceHigh,
                    color: s.finished ? AppColors.warning : AppColors.accent,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatClock(s.displaySeconds),
                      key: const Key('timer-display'),
                      style: theme.textTheme.displayLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (s.finished)
                      const Text(
                        'Repos terminé',
                        style: TextStyle(color: AppColors.warning),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        if (isRest)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final sec in _restPresets)
                ChoiceChip(
                  label: Text('${sec}s'),
                  selected: s.restSeconds == sec,
                  onSelected: s.running ? null : (_) => n.setRestSeconds(sec),
                ),
            ],
          )
        else ...[
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final k in HoldKind.values)
                ChoiceChip(
                  label: Text(k.label),
                  selected: s.holdKind == k,
                  onSelected: s.running ? null : (_) => n.setHoldKind(k),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _BestHold(kind: s.holdKind),
        ],
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 64,
                child: FilledButton.icon(
                  onPressed: s.running ? n.pause : n.start,
                  icon: Icon(s.running ? LucideIcons.pause : LucideIcons.play),
                  label: Text(
                    s.running ? 'Pause' : 'Démarrer',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 64,
                child: OutlinedButton(
                  onPressed: (s.elapsedMs > 0 || s.running)
                      ? () => _stop(ref, isRest)
                      : null,
                  child: Text(isRest ? 'Reset' : 'Stop'),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _stop(WidgetRef ref, bool isRest) {
    final result = ref.read(timerProvider.notifier).stop();
    if (result != null) {
      ref
          .read(todayProvider.notifier)
          .recordHold(result.kind.id, result.seconds);
    }
  }
}

class _BestHold extends ConsumerWidget {
  const _BestHold({required this.kind});

  final HoldKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final best = ref.watch(todayProvider).holds[kind.id];
    return Text(
      best == null
          ? 'Aucune tenue aujourd\'hui'
          : 'Record du jour : ${formatClock(best)}',
      textAlign: TextAlign.center,
      style: const TextStyle(color: AppColors.textMuted),
    );
  }
}
