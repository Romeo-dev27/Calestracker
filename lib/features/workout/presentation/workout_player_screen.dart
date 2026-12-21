import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../equipment/presentation/adaptation_widgets.dart';
import '../../equipment/presentation/equipment_providers.dart';
import '../../profile/domain/profile.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../skills/presentation/skills_providers.dart';
import '../../skills/widgets/form_illustrations/form_illustration.dart';
import '../../timer/data/timer_device.dart';
import '../../timer/domain/timer_state.dart';
import '../../timer/presentation/timer_providers.dart';
import '../../today/presentation/today_providers.dart';
import '../domain/workout_session.dart';

/// Ouvre la séance guidée en plein écran (au-dessus de la navigation).
void openWorkoutPlayer(BuildContext context) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => const WorkoutPlayerScreen(),
    ),
  );
}

/// Séance guidée : enchaîne les exercices du jour, une série par tap, avec
/// repos (ou hold) chronométré, bip et écran maintenu allumé.
class WorkoutPlayerScreen extends ConsumerStatefulWidget {
  const WorkoutPlayerScreen({super.key});

  @override
  ConsumerState<WorkoutPlayerScreen> createState() =>
      _WorkoutPlayerScreenState();
}

class _WorkoutPlayerScreenState extends ConsumerState<WorkoutPlayerScreen> {
  late WorkoutSession _session;
  late final TimerNotifier _timer;
  late final TimerDevice _device;
  int _reps = 0;
  bool _holdBeeped = false;

  @override
  void initState() {
    super.initState();
    _timer = ref.read(timerProvider.notifier);
    _device = ref.read(timerDeviceProvider);
    _session = WorkoutSession.build(
      program: ref.read(todayPlanProvider),
      log: ref.read(todayProvider),
      progress: ref.read(skillProgressProvider),
      resolver: ref.read(adaptationResolverProvider),
    );
    // Différé : on ne modifie pas un provider pendant la construction.
    Future.microtask(() {
      if (!mounted) return;
      _timer.stop();
      _awake(true);
    });
  }

  @override
  void dispose() {
    // Fermeture (croix ou retour) : le chrono s'arrête, l'écran peut s'éteindre.
    // Différé : on ne modifie pas un provider pendant le démontage.
    final timer = _timer;
    final device = _device;
    Future.microtask(() {
      timer.stop();
      device.keepAwake(false);
    });
    super.dispose();
  }

  void _awake(bool on) => _device.keepAwake(on);

  void _validateSet() {
    final item = _session.current;
    if (item == null) return;
    HapticFeedback.mediumImpact();
    if (item.isHold) {
      final r = _timer.stop();
      if (r != null) {
        ref.read(todayProvider.notifier).recordHold(r.kind.id, r.seconds);
      }
    } else {
      final n = _session.currentTarget;
      ref.read(todayProvider.notifier).addReps(item.exerciseId!, n);
      _reps += n;
    }
    _holdBeeped = false;
    setState(() => _session = _session.completeSet());
    if (_session.phase == WorkoutPhase.rest) {
      _timer.setRestSeconds(item.restSeconds);
      _timer.start();
    }
    _awake(true);
  }

  void _startHold() {
    final item = _session.current;
    if (item?.hold == null) return;
    HapticFeedback.selectionClick();
    _timer.setMode(TimerMode.hold);
    _timer.setHoldKind(item!.hold!);
    _timer.start();
    _awake(true);
  }

  void _endRest() {
    _timer.stop();
    setState(() => _session = _session.endRest());
    _awake(true);
  }

  void _skip() {
    _timer.stop();
    _holdBeeped = false;
    setState(() => _session = _session.skipItem());
    _awake(true);
  }

  @override
  Widget build(BuildContext context) {
    // Repos terminé : on enchaîne automatiquement. Hold : bip à l'objectif.
    ref.listen(timerProvider, (prev, next) {
      if (_session.phase == WorkoutPhase.rest &&
          next.finished &&
          prev?.finished != true) {
        setState(() => _session = _session.endRest());
        _awake(true);
      }
      final item = _session.current;
      if (_session.phase == WorkoutPhase.work &&
          item != null &&
          item.isHold &&
          next.mode == TimerMode.hold &&
          next.running &&
          !_holdBeeped &&
          next.displaySeconds >= _session.currentTarget) {
        _holdBeeped = true;
        _device.alert();
      }
    });
    final timer = ref.watch(timerProvider);
    final level = ref.watch(levelProvider);
    final p = context.pal;

    return Scaffold(
      key: const Key('workout-player'),
      appBar: AppBar(
        leading: IconButton(
          key: const Key('workout-close'),
          tooltip: 'Fermer la séance',
          icon: const Icon(LucideIcons.x),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Séance guidée'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SlimBar(
              value: _session.progress,
              color: p.accent,
              height: 4,
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              children: switch (_session.phase) {
                WorkoutPhase.done => _done(context),
                WorkoutPhase.rest => _rest(context, timer, level),
                WorkoutPhase.work => _work(context, timer, level),
              },
            ),
          ),
        ),
      ),
    );
  }

  bool _showFigure(Level level) => level != Level.advanced;

  List<Widget> _work(BuildContext context, TimerState timer, Level level) {
    final p = context.pal;
    final item = _session.current!;
    final style = SkillStyle.of(item.skillId);
    final holdRunning =
        item.isHold && timer.mode == TimerMode.hold && timer.running;
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              item.skillName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.muted, fontWeight: FontWeight.w600),
            ),
          ),
          Pill(
            'Série ${_session.set + 1} / ${item.sets.length}',
            color: style.color,
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        item.name.toUpperCase(),
        key: const Key('workout-exercise'),
        style: displayStyle(34, color: p.text, height: 1),
      ),
      if (item.isAdapted) ...[
        const SizedBox(height: 8),
        Text(
          'Adapté · remplace ${item.variantOf}',
          key: const Key('workout-adapted'),
          style: TextStyle(color: p.accentText, fontWeight: FontWeight.w700),
        ),
      ],
      if (item.safety != null) ...[
        const SizedBox(height: 8),
        SafetyLine(item.safety!),
      ],
      const SizedBox(height: 20),
      if ((level == Level.beginner || item.isAdapted) && item.pose != null) ...[
        FormIllustration(pose: item.pose!, height: 170),
        const SizedBox(height: 20),
      ],
      AppCard(
        hero: true,
        child: Column(
          children: [
            Text(
              item.isHold
                  ? '${holdRunning ? timer.displaySeconds : _session.currentTarget}'
                  : '${_session.currentTarget}',
              key: const Key('workout-target'),
              style: displayStyle(96, color: p.accentText, height: 1),
            ),
            Text(
              item.isHold
                  ? (holdRunning
                        ? 'secondes · objectif ${_session.currentTarget} s'
                        : 'secondes à tenir')
                  : 'reps',
              style: TextStyle(color: p.muted),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      SizedBox(
        height: 64,
        child: item.isHold && !holdRunning
            ? FilledButton.icon(
                key: const Key('workout-start-hold'),
                onPressed: _startHold,
                icon: const Icon(LucideIcons.play),
                label: const Text('Démarrer le hold'),
              )
            : FilledButton.icon(
                key: const Key('workout-validate'),
                onPressed: _validateSet,
                icon: const Icon(LucideIcons.check),
                label: Text(item.isHold ? 'Terminer le hold' : 'Série validée'),
              ),
      ),
      const SizedBox(height: 8),
      TextButton(
        key: const Key('workout-skip'),
        onPressed: _skip,
        child: const Text('Passer cet exercice'),
      ),
    ];
  }

  List<Widget> _rest(BuildContext context, TimerState timer, Level level) {
    final p = context.pal;
    final next = _session.current;
    return [
      Center(
        child: Text(
          'REPOS',
          style: displayStyle(28, color: p.muted, letterSpacing: 2),
        ),
      ),
      const SizedBox(height: 16),
      Center(
        child: ProgressRing(
          value: timer.restRatio,
          size: 200,
          child: Text(
            formatClock(timer.displaySeconds),
            key: const Key('workout-rest-clock'),
            style: displayStyle(52, color: p.text, height: 1),
          ),
        ),
      ),
      const SizedBox(height: 20),
      if (next != null) ...[
        Text(
          'Ensuite : ${next.name} · ${next.isHold ? '${_session.currentTarget} s' : '${_session.currentTarget} reps'}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        if (next.safety != null) ...[
          const SizedBox(height: 8),
          SafetyLine(next.safety!),
        ],
        const SizedBox(height: 16),
        // Posture à revoir entre les séries (Débutant / Intermédiaire).
        if ((_showFigure(level) || next.isAdapted) && next.pose != null) ...[
          FormIllustration(
            key: const Key('workout-figure'),
            pose: next.pose!,
            height: 170,
            semanticLabel: 'Posture : ${next.name}',
          ),
          const SizedBox(height: 16),
        ],
      ],
      SizedBox(
        height: 56,
        child: OutlinedButton.icon(
          key: const Key('workout-skip-rest'),
          onPressed: _endRest,
          icon: const Icon(LucideIcons.skipForward),
          label: const Text('Passer le repos'),
        ),
      ),
    ];
  }

  List<Widget> _done(BuildContext context) {
    final p = context.pal;
    final nothing = _session.isEmpty;
    return [
      const SizedBox(height: 24),
      Center(
        child: Icon(LucideIcons.circleCheck, size: 64, color: p.accentText),
      ),
      const SizedBox(height: 16),
      Text(
        nothing ? 'RIEN À FAIRE AUJOURD\'HUI' : 'SÉANCE TERMINÉE',
        key: const Key('workout-done'),
        textAlign: TextAlign.center,
        style: displayStyle(34, color: p.text, height: 1),
      ),
      const SizedBox(height: 8),
      Text(
        nothing
            ? 'Tous tes objectifs du jour sont déjà atteints.'
            : '$_reps reps validées pendant la séance.',
        textAlign: TextAlign.center,
        style: TextStyle(color: p.muted),
      ),
      const SizedBox(height: 24),
      SizedBox(
        height: 56,
        child: FilledButton(
          key: const Key('workout-finish'),
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Fermer'),
        ),
      ),
    ];
  }
}
