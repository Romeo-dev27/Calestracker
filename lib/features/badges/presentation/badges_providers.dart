import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/profile_kv.dart';
import '../../../core/utils/date_utils.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../stats/presentation/stats_providers.dart';
import '../../today/presentation/today_providers.dart';
import '../domain/badges.dart';

const _ledgerKey = 'badges';

/// Badges du profil actif, avec leur progression.
final badgesProvider = Provider<List<BadgeStatus>>(
  (ref) => computeBadges(
    ref.watch(allDaysProvider),
    ref.watch(programProvider),
    ref.watch(levelProvider),
  ),
);

/// Défi du mois en cours.
final monthlyChallengeProvider = Provider<MonthlyChallenge>(
  (ref) => monthlyChallengeOf(
    ref.watch(allDaysProvider),
    ref.watch(programProvider),
    ref.watch(levelProvider),
    clock.now(),
  ),
);

/// Ids acquis d'après l'historique actuel.
final earnedBadgeIdsProvider = Provider<Set<String>>(
  (ref) => earnedBadgeIds(
    ref.watch(allDaysProvider),
    ref.watch(programProvider),
    ref.watch(levelProvider),
  ),
);

/// Registre des badges débloqués (id -> date « AAAA-MM-JJ »), par profil.
/// Un badge débloqué le reste, même si l'historique change ensuite.
class BadgeLedgerNotifier extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() {
    final kv = ref.watch(profileKvProvider);
    final raw = kv.read(_ledgerKey);
    if (raw is Map) {
      return {
        for (final e in raw.entries)
          if (e.key is String && e.value is String)
            e.key as String: e.value as String,
      };
    }
    // Premier passage pour ce profil : on enregistre sans notifier ce qui
    // est déjà acquis (pas de pluie de toasts à la mise à jour de l'app).
    final initial = {
      for (final id in ref.read(earnedBadgeIdsProvider))
        id: dayKey(clock.now()),
    };
    kv.write(_ledgerKey, initial);
    return initial;
  }

  /// Enregistre les nouveaux badges acquis et les renvoie (pour le toast).
  List<String> sync(Set<String> earned) {
    final fresh = earned.where((id) => !state.containsKey(id)).toList();
    if (fresh.isEmpty) return const [];
    final today = dayKey(clock.now());
    state = {...state, for (final id in fresh) id: today};
    ref.read(profileKvProvider).write(_ledgerKey, state);
    return fresh;
  }
}

final badgeLedgerProvider =
    NotifierProvider<BadgeLedgerNotifier, Map<String, String>>(
      BadgeLedgerNotifier.new,
    );

/// Derniers badges débloqués, du plus récent au plus ancien (titres).
final recentBadgeTitlesProvider = Provider<List<String>>((ref) {
  final ledger = ref.watch(badgeLedgerProvider);
  final catalog = ref.watch(badgesProvider);
  final ids = ledger.keys.toList()
    ..sort((a, b) {
      final byDate = ledger[b]!.compareTo(ledger[a]!);
      return byDate != 0 ? byDate : a.compareTo(b);
    });
  return [for (final id in ids) badgeTitle(id, catalog)];
});
