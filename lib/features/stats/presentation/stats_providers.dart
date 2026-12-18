import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../today/domain/day_log.dart';
import '../../today/presentation/today_providers.dart';
import '../domain/stats.dart';

/// Tous les jours enregistrés (le jour en cours est toujours à jour).
final allDaysProvider = Provider<Map<String, DayLog>>((ref) {
  final today = ref.watch(todayProvider);
  return {...ref.watch(dayRepositoryProvider).loadAll(), today.date: today};
});

final streakProvider = Provider<StreakStats>(
  (ref) => computeStreaks(
    ref.watch(allDaysProvider),
    ref.watch(programProvider),
    clock.now(),
  ),
);

/// Onglet affiché dans Stats : 0 = Vue d'ensemble, 1 = Weekly Review.
class StatsTabNotifier extends Notifier<int> {
  @override
  int build() => 0;
  void select(int i) => state = i;
}

final statsTabProvider = NotifierProvider<StatsTabNotifier, int>(
  StatsTabNotifier.new,
);
