enum TimerMode { rest, hold }

/// Exercices de tenue (secondes).
enum HoldKind {
  frontLever('front-lever', 'Front Lever'),
  handstand('handstand', 'Handstand'),
  deadHang('dead-hang', 'Dead Hang'),
  frogStand('frog-stand', 'Frog Stand'),
  hollowBody('hollow-body', 'Hollow Body');

  const HoldKind(this.id, this.label);
  final String id;
  final String label;
}

/// État affichable du timer. Le temps est compté en millisecondes écoulées.
class TimerState {
  const TimerState({
    this.mode = TimerMode.rest,
    this.restSeconds = 90,
    this.holdKind = HoldKind.frontLever,
    this.elapsedMs = 0,
    this.running = false,
    this.finished = false,
  });

  final TimerMode mode;
  final int restSeconds;
  final HoldKind holdKind;
  final int elapsedMs;
  final bool running;

  /// Repos terminé (compte à rebours arrivé à 0).
  final bool finished;

  /// Secondes affichées : restantes en repos (arrondi au-dessus), écoulées en hold.
  int get displaySeconds => mode == TimerMode.rest
      ? (((restSeconds * 1000 - elapsedMs).clamp(0, restSeconds * 1000) +
                999) ~/
            1000)
      : elapsedMs ~/ 1000;

  /// Progression 0..1 de l'anneau (repos uniquement).
  double get restRatio => mode == TimerMode.rest
      ? (elapsedMs / (restSeconds * 1000)).clamp(0.0, 1.0)
      : 0;

  TimerState copyWith({
    TimerMode? mode,
    int? restSeconds,
    HoldKind? holdKind,
    int? elapsedMs,
    bool? running,
    bool? finished,
  }) => TimerState(
    mode: mode ?? this.mode,
    restSeconds: restSeconds ?? this.restSeconds,
    holdKind: holdKind ?? this.holdKind,
    elapsedMs: elapsedMs ?? this.elapsedMs,
    running: running ?? this.running,
    finished: finished ?? this.finished,
  );
}

String formatClock(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}
