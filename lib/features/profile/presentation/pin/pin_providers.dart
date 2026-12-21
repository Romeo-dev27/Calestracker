import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/security/pin_hasher.dart';
import '../../domain/profile.dart';
import '../profile_providers.dart';

/// Profils déverrouillés pendant cette session (mémoire seulement : rien
/// n'est écrit, tout se reverrouille à la fermeture de l'app).
class UnlockedProfilesNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    // On quitte un profil : il se reverrouille (PIN redemandé au retour).
    ref.listen(activeProfileProvider.select((p) => p?.id), (prev, next) {
      if (prev != null && prev != next && state.contains(prev)) {
        state = {...state}..remove(prev);
      }
    });
    return const {};
  }

  void unlock(String id) => state = {...state, id};
  void lock(String id) => state = {...state}..remove(id);
}

final unlockedProfilesProvider =
    NotifierProvider<UnlockedProfilesNotifier, Set<String>>(
      UnlockedProfilesNotifier.new,
    );

/// Le profil actif doit-il être déverrouillé avant d'afficher l'app ?
final activeProfileLockedProvider = Provider<bool>((ref) {
  final p = ref.watch(activeProfileProvider);
  if (p == null || !p.isLocked) return false;
  return !ref.watch(unlockedProfilesProvider).contains(p.id);
});

/// Résultat d'une saisie de PIN.
enum PinCheck { ok, wrong, lockedOut }

/// Anti force brute : après [maxAttempts] erreurs, attente croissante
/// (30 s, 60 s, 120 s...) avant un nouvel essai. Par profil, en mémoire.
class PinGuard {
  PinGuard({this.maxAttempts = 5});

  final int maxAttempts;
  final Map<String, int> _fails = {};
  final Map<String, DateTime> _lockedUntil = {};
  final Map<String, int> _lockouts = {};

  Duration? remainingLock(String profileId) {
    final until = _lockedUntil[profileId];
    if (until == null) return null;
    final left = until.difference(clock.now());
    return left.isNegative ? null : left;
  }

  PinCheck check(Profile profile, String pin) {
    final stored = profile.pin;
    if (stored == null) return PinCheck.ok;
    if (remainingLock(profile.id) != null) return PinCheck.lockedOut;
    if (PinHasher.verify(pin, stored)) {
      _fails.remove(profile.id);
      _lockouts.remove(profile.id);
      _lockedUntil.remove(profile.id);
      return PinCheck.ok;
    }
    final n = (_fails[profile.id] ?? 0) + 1;
    if (n >= maxAttempts) {
      final k = (_lockouts[profile.id] ?? 0) + 1;
      _lockouts[profile.id] = k;
      _fails.remove(profile.id);
      _lockedUntil[profile.id] = clock.now().add(
        Duration(seconds: 30 * (1 << (k - 1).clamp(0, 6))),
      );
      return PinCheck.lockedOut;
    }
    _fails[profile.id] = n;
    return PinCheck.wrong;
  }
}

final pinGuardProvider = Provider<PinGuard>((ref) => PinGuard());

/// Définit ou retire le PIN d'un profil.
Future<void> setProfilePin(WidgetRef ref, Profile profile, String? pin) async {
  final hash = pin == null ? null : PinHasher.hash(pin);
  await ref.read(profilesProvider.notifier).update(profile.withPin(hash));
  // Celui qui vient de définir le PIN est déjà authentifié.
  ref.read(unlockedProfilesProvider.notifier).unlock(profile.id);
}
