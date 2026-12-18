import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/timer_device.dart';
import '../domain/timer_state.dart';

final timerDeviceProvider = Provider<TimerDevice>(
  (ref) => PlatformTimerDevice(),
);

/// Chrono basé sur l'horloge (pas sur le nombre de ticks) : reste juste même si
/// l'app est ralentie en arrière-plan.
class TimerNotifier extends Notifier<TimerState> {
  Timer? _ticker;
  DateTime? _last;

  @override
  TimerState build() {
    final device = ref.read(timerDeviceProvider);
    ref.onDispose(() {
      _ticker?.cancel();
      device.keepAwake(false);
    });
    return const TimerState();
  }

  void setMode(TimerMode mode) {
    if (mode == state.mode) return;
    _stopTicker();
    state = TimerState(
      mode: mode,
      restSeconds: state.restSeconds,
      holdKind: state.holdKind,
    );
  }

  void setRestSeconds(int seconds) {
    _stopTicker();
    state = TimerState(
      mode: TimerMode.rest,
      restSeconds: seconds,
      holdKind: state.holdKind,
    );
  }

  void setHoldKind(HoldKind kind) => state = state.copyWith(holdKind: kind);

  void start() {
    if (state.running) return;
    // Repos terminé : un nouvel appui relance depuis le début.
    state = state.copyWith(
      running: true,
      elapsedMs: state.finished ? 0 : state.elapsedMs,
      finished: false,
    );
    _last = clock.now();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
    ref.read(timerDeviceProvider).keepAwake(true);
  }

  void pause() {
    if (!state.running) return;
    _tick();
    _stopTicker();
    state = state.copyWith(running: false);
  }

  /// Arrête et remet à zéro. En mode Hold, renvoie la tenue réalisée
  /// (null si elle dure moins d'une seconde).
  ({HoldKind kind, int seconds})? stop() {
    if (state.running) _tick();
    final seconds = state.elapsedMs ~/ 1000;
    final kind = state.holdKind;
    final wasHold = state.mode == TimerMode.hold;
    _stopTicker();
    state = TimerState(
      mode: state.mode,
      restSeconds: state.restSeconds,
      holdKind: kind,
    );
    return wasHold && seconds > 0 ? (kind: kind, seconds: seconds) : null;
  }

  void _tick() {
    final now = clock.now();
    final delta = now.difference(_last ?? now).inMilliseconds;
    _last = now;
    final elapsed = state.elapsedMs + delta;
    if (state.mode == TimerMode.rest && elapsed >= state.restSeconds * 1000) {
      _stopTicker();
      state = state.copyWith(
        elapsedMs: state.restSeconds * 1000,
        running: false,
        finished: true,
      );
      ref.read(timerDeviceProvider).alert();
      return;
    }
    state = state.copyWith(elapsedMs: elapsed);
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
    ref.read(timerDeviceProvider).keepAwake(false);
  }
}

final timerProvider = NotifierProvider<TimerNotifier, TimerState>(
  TimerNotifier.new,
);
