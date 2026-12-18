import 'package:calisthenics_app/features/timer/data/timer_device.dart';
import 'package:calisthenics_app/features/timer/domain/timer_state.dart';
import 'package:calisthenics_app/features/timer/presentation/timer_providers.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeDevice implements TimerDevice {
  int alerts = 0;
  final awake = <bool>[];
  @override
  Future<void> alert() async => alerts++;
  @override
  Future<void> keepAwake(bool on) async => awake.add(on);
}

void main() {
  test('repos : décompte, alerte à 0 et écran relâché', () {
    fakeAsync((async) {
      final device = _FakeDevice();
      final c = ProviderContainer(
        overrides: [timerDeviceProvider.overrideWithValue(device)],
      );
      addTearDown(c.dispose);
      final n = c.read(timerProvider.notifier);
      n.setRestSeconds(30);
      expect(c.read(timerProvider).displaySeconds, 30);
      n.start();
      expect(device.awake.last, isTrue);
      async.elapse(const Duration(seconds: 10));
      expect(c.read(timerProvider).displaySeconds, 20);
      async.elapse(const Duration(seconds: 21));
      final s = c.read(timerProvider);
      expect(s.finished, isTrue);
      expect(s.running, isFalse);
      expect(s.displaySeconds, 0);
      expect(device.alerts, 1);
      expect(device.awake.last, isFalse);
    });
  });

  test('pause conserve le temps écoulé', () {
    fakeAsync((async) {
      final c = ProviderContainer(
        overrides: [timerDeviceProvider.overrideWithValue(_FakeDevice())],
      );
      addTearDown(c.dispose);
      final n = c.read(timerProvider.notifier);
      n.setMode(TimerMode.hold);
      n.start();
      async.elapse(const Duration(seconds: 5));
      n.pause();
      async.elapse(const Duration(seconds: 20));
      expect(c.read(timerProvider).displaySeconds, 5);
    });
  });

  test('hold : stop renvoie la tenue et remet à zéro', () {
    fakeAsync((async) {
      final c = ProviderContainer(
        overrides: [timerDeviceProvider.overrideWithValue(_FakeDevice())],
      );
      addTearDown(c.dispose);
      final n = c.read(timerProvider.notifier);
      n.setMode(TimerMode.hold);
      n.setHoldKind(HoldKind.handstand);
      n.start();
      async.elapse(const Duration(seconds: 12));
      final r = n.stop();
      expect(r, isNotNull);
      expect(r!.kind, HoldKind.handstand);
      expect(r.seconds, 12);
      expect(c.read(timerProvider).elapsedMs, 0);
      expect(n.stop(), isNull);
    });
  });

  test('formatClock', () {
    expect(formatClock(0), '00:00');
    expect(formatClock(125), '02:05');
  });
}
