import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/profile_kv.dart';
import '../../../core/utils/date_utils.dart';
import '../../stats/domain/stats.dart';
import '../../stats/presentation/stats_providers.dart';
import '../../today/presentation/today_providers.dart';
import '../domain/overload_suggestion.dart';

const _key = 'overload-snooze';

/// Exercices ignorés : exerciseId -> date jusqu'à laquelle on ne redemande pas.
class OverloadSnoozeNotifier extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() {
    final raw = ref.watch(profileKvProvider).read(_key);
    if (raw is! Map) return const {};
    return {
      for (final e in raw.entries)
        if (e.key is String && e.value is String)
          e.key as String: e.value as String,
    };
  }

  Future<void> snooze(String exerciseId) async {
    final until = dayKey(addDays(clock.now(), kOverloadSnoozeDays));
    state = {...state, exerciseId: until};
    await ref.read(profileKvProvider).write(_key, state);
  }
}

final overloadSnoozeProvider =
    NotifierProvider<OverloadSnoozeNotifier, Map<String, String>>(
      OverloadSnoozeNotifier.new,
    );

final overloadSuggestionProvider = Provider<OverloadSuggestion?>(
  (ref) => suggestOverload(
    days: ref.watch(allDaysProvider),
    program: ref.watch(programProvider),
    today: clock.now(),
    snoozedUntil: ref.watch(overloadSnoozeProvider),
  ),
);

/// Accepte la suggestion : met à jour l'objectif dans le programme (Hive).
Future<void> acceptOverload(WidgetRef ref, OverloadSuggestion s) {
  final program = ref.read(programProvider);
  return ref
      .read(programProvider.notifier)
      .save(withExerciseTarget(program, s.exercise.id, s.newTarget));
}
