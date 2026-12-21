import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../../../core/storage/storage.dart';
import '../../../core/utils/date_utils.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../program/data/program_repository.dart';
import '../../program/domain/program.dart';
import '../../program/domain/program_mode.dart';
import '../../program/presentation/program_mode_providers.dart';
import '../../records/domain/records.dart';
import '../../timer/domain/timer_state.dart';
import '../data/day_repository.dart';
import '../domain/day_log.dart';

final programRepositoryProvider = Provider<ProgramStore>(
  (ref) => ProgramRepository(
    Hive.box<String>(Boxes.program),
    prefix: ref.watch(profilePrefixProvider),
  ),
);

final dayRepositoryProvider = Provider<DayStore>(
  (ref) => DayRepository(
    Hive.box<String>(Boxes.days),
    prefix: ref.watch(profilePrefixProvider),
  ),
);

/// Programme du profil actif (modifiable depuis l'éditeur).
class ProgramNotifier extends Notifier<Program> {
  @override
  Program build() => ref.watch(programRepositoryProvider).load();

  Future<void> save(Program next) async {
    state = next;
    await ref.read(programRepositoryProvider).save(next);
  }
}

final programProvider = NotifierProvider<ProgramNotifier, Program>(
  ProgramNotifier.new,
);

/// Records connus AVANT aujourd'hui : sert à détecter un record battu.
final recordBaselineProvider = Provider<RecordBaseline>((ref) {
  final all = ref.watch(dayRepositoryProvider).loadAll();
  return RecordBaseline.fromDays(all, excludeDate: dayKey(clock.now()));
});

/// Dernier record battu (le shell l'affiche en toast).
class PrEventNotifier extends Notifier<PrEvent?> {
  @override
  PrEvent? build() => null;

  void emit(PrEvent e) => state = e;
}

final prEventProvider = NotifierProvider<PrEventNotifier, PrEvent?>(
  PrEventNotifier.new,
);

/// Journal du jour courant, sauvegardé à chaque modification.
class TodayNotifier extends Notifier<DayLog> {
  @override
  DayLog build() => ref.watch(dayRepositoryProvider).load(dayKey(clock.now()));

  void addReps(String exerciseId, int delta) {
    final before = state.repsOf(exerciseId);
    _update(state.addReps(exerciseId, delta));
    final after = state.repsOf(exerciseId);
    final best = ref.read(recordBaselineProvider).reps[exerciseId] ?? 0;
    if (best > 0 && before <= best && after > best) {
      final name = ref
          .read(programProvider)
          .allExercises
          .where((e) => e.id == exerciseId)
          .map((e) => e.name)
          .firstOrNull;
      HapticFeedback.heavyImpact();
      ref
          .read(prEventProvider.notifier)
          .emit(
            PrEvent(
              label: name ?? exerciseId,
              value: after,
              previous: best,
              isHold: false,
            ),
          );
    }
  }

  void recordHold(String holdId, int seconds) {
    final before = state.holds[holdId] ?? 0;
    _update(state.recordHold(holdId, seconds));
    final after = state.holds[holdId] ?? 0;
    final best = ref.read(recordBaselineProvider).holds[holdId] ?? 0;
    if (best > 0 && before <= best && after > best) {
      final label =
          HoldKind.values
              .where((k) => k.id == holdId)
              .map((k) => k.label)
              .firstOrNull ??
          holdId;
      HapticFeedback.heavyImpact();
      ref
          .read(prEventProvider.notifier)
          .emit(
            PrEvent(label: label, value: after, previous: best, isHold: true),
          );
    }
  }

  void toggleDiscipline(String id) => _update(state.toggleDiscipline(id));

  void _update(DayLog next) {
    // La journée garde la trace du mode actif : changer de mode plus tard ne
    // re-note jamais une journée passée.
    next = next.stamped(ref.read(programModeProvider));
    state = next;
    ref.read(dayRepositoryProvider).save(next);
  }
}

final todayProvider = NotifierProvider<TodayNotifier, DayLog>(
  TodayNotifier.new,
);

/// Exercices dont le record est battu AUJOURD'HUI (badge « PR »).
final todayRecordsProvider = Provider<Set<String>>((ref) {
  final log = ref.watch(todayProvider);
  final base = ref.watch(recordBaselineProvider);
  return {
    for (final e in log.reps.entries)
      if ((base.reps[e.key] ?? 0) > 0 && e.value > base.reps[e.key]!) e.key,
  };
});

/// Programme du jour selon le mode (Hybride : tout + fondations ; Structuré :
/// le split du jour de la semaine). Le programme enregistré n'est pas modifié.
final todayPlanProvider = Provider<Program>((ref) {
  final core = ref.watch(programProvider);
  final mode = ref.watch(programModeProvider);
  return ProgramPlan.forMode(core, mode, clock.now().weekday);
});
