import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../stats/presentation/stats_providers.dart';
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
    final p = context.pal;
    final isRest = s.mode == TimerMode.rest;
    final ringColor = s.finished ? p.warning : p.accent;
    final ringValue = isRest ? 1 - s.restRatio : (s.elapsedMs % 60000) / 60000;
    final side = (MediaQuery.sizeOf(context).width - 64).clamp(220.0, 320.0);

    final dial = Center(
      child: ProgressRing(
        value: isRest
            ? ringValue
            : (s.running || s.elapsedMs > 0 ? ringValue : 0),
        size: side,
        stroke: 16,
        color: ringColor,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              formatClock(s.displaySeconds),
              key: const Key('timer-display'),
              style: TextStyle(
                fontSize: side * 0.24,
                fontWeight: FontWeight.w800,
                letterSpacing: -2,
                fontFeatures: tabular,
              ),
            ),
            Text(
              s.finished
                  ? 'Repos terminé'
                  : isRest
                  ? 'Repos'
                  : s.holdKind.label,
              style: TextStyle(
                color: s.finished ? p.warning : p.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );

    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isRest)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sec in _restPresets)
                ChoiceChip(
                  label: Text(
                    '${sec}s',
                    style: const TextStyle(fontFeatures: tabular),
                  ),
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
          const SizedBox(height: 16),
          _Records(kind: s.holdKind),
        ],
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 64,
                child: FilledButton.icon(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    s.running ? n.pause() : n.start();
                  },
                  icon: Icon(s.running ? LucideIcons.pause : LucideIcons.play),
                  label: Text(
                    s.running ? 'Pause' : 'Démarrer',
                    style: const TextStyle(fontSize: 16),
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
                      ? () => _stop(ref)
                      : null,
                  child: Text(isRest ? 'Reset' : 'Stop'),
                ),
              ),
            ),
          ],
        ),
      ],
    );

    return PageBody(
      title: 'Timer',
      subtitle: isRest ? 'Chronomètre de repos' : 'Mode Hold',
      children: [
        SegmentedButton<TimerMode>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: TimerMode.rest, label: Text('Repos')),
            ButtonSegment(value: TimerMode.hold, label: Text('Hold')),
          ],
          selected: {s.mode},
          onSelectionChanged: (v) => n.setMode(v.first),
        ),
        const SizedBox(height: 16),
        AppCard(
          glow: s.running ? ringColor : null,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          child: LayoutBuilder(
            builder: (context, c) => c.maxWidth >= 640
                ? Row(
                    children: [
                      Expanded(child: dial),
                      const SizedBox(width: 24),
                      Expanded(child: controls),
                    ],
                  )
                : Column(
                    children: [dial, const SizedBox(height: 28), controls],
                  ),
          ),
        ),
      ],
    );
  }

  void _stop(WidgetRef ref) {
    final result = ref.read(timerProvider.notifier).stop();
    if (result != null) {
      ref
          .read(todayProvider.notifier)
          .recordHold(result.kind.id, result.seconds);
    }
  }
}

/// Record du jour et record absolu pour une tenue.
class _Records extends ConsumerWidget {
  const _Records({required this.kind});

  final HoldKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(allDaysProvider);
    final today = ref.watch(todayProvider).holds[kind.id];
    var best = 0;
    for (final d in days.values) {
      final h = d.holds[kind.id] ?? 0;
      if (h > best) best = h;
    }
    return Row(
      children: [
        Expanded(
          child: _Record(
            label: 'Record du jour',
            value: today == null ? '—' : formatClock(today),
            icon: LucideIcons.timer,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _Record(
            label: 'Record absolu',
            value: best == 0 ? '—' : formatClock(best),
            icon: LucideIcons.trophy,
            highlight: true,
          ),
        ),
      ],
    );
  }
}

class _Record extends StatelessWidget {
  const _Record({
    required this.label,
    required this.value,
    required this.icon,
    this.highlight = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surfaceHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: highlight ? p.warning : p.muted),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              fontFeatures: tabular,
            ),
          ),
          Text(label, style: TextStyle(color: p.muted, fontSize: 12)),
        ],
      ),
    );
  }
}
