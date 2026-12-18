import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Effets de bord du timer (son, écran allumé, vibration), isolés pour les tests.
abstract class TimerDevice {
  Future<void> alert();
  Future<void> keepAwake(bool on);
}

class PlatformTimerDevice implements TimerDevice {
  final AudioPlayer _player = AudioPlayer();

  @override
  Future<void> alert() async {
    HapticFeedback.mediumImpact();
    try {
      await _player.setVolume(0.5); // discret
      await _player.play(AssetSource('sounds/beep.wav'));
    } catch (_) {
      // Pas de son disponible (navigateur bloquant l'audio, etc.) : on ignore.
    }
  }

  @override
  Future<void> keepAwake(bool on) async {
    try {
      await (on ? WakelockPlus.enable() : WakelockPlus.disable());
    } catch (_) {
      // Non supporté sur cette plateforme : sans importance.
    }
  }
}
