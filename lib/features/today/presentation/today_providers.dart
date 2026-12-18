import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../../../core/storage/storage.dart';
import '../../../core/utils/date_utils.dart';
import '../../program/data/program_repository.dart';
import '../../program/domain/program.dart';
import '../data/day_repository.dart';
import '../domain/day_log.dart';

final programRepositoryProvider = Provider<ProgramStore>(
  (ref) => ProgramRepository(Hive.box<String>(Boxes.program)),
);

final dayRepositoryProvider = Provider<DayStore>(
  (ref) => DayRepository(Hive.box<String>(Boxes.days)),
);

final programProvider = Provider<Program>(
  (ref) => ref.watch(programRepositoryProvider).load(),
);

/// Journal du jour courant, sauvegardé à chaque modification.
class TodayNotifier extends Notifier<DayLog> {
  @override
  DayLog build() => ref.read(dayRepositoryProvider).load(dayKey(clock.now()));

  void addReps(String exerciseId, int delta) =>
      _update(state.addReps(exerciseId, delta));

  void recordHold(String holdId, int seconds) =>
      _update(state.recordHold(holdId, seconds));

  void toggleDiscipline(String id) => _update(state.toggleDiscipline(id));

  void _update(DayLog next) {
    state = next;
    ref.read(dayRepositoryProvider).save(next);
  }
}

final todayProvider = NotifierProvider<TodayNotifier, DayLog>(
  TodayNotifier.new,
);
