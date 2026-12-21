import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../../../core/storage/profile_kv.dart';
import '../../../core/storage/storage.dart';
import '../../profile/presentation/profile_providers.dart';
import '../data/equipment_repository.dart';
import '../domain/equipment.dart';
import '../domain/exercise_substitutions.dart';

final equipmentRepositoryProvider = Provider<EquipmentRepository>(
  (ref) => EquipmentRepository(ref.watch(profileKvProvider)),
);

/// Écrit la configuration matériel d'un nouveau profil (remplaçable en test).
/// Sans Hive (tests), ne fait rien.
final equipmentSeederProvider =
    Provider<Future<void> Function(String profileId, EquipmentConfig config)>(
      (ref) => (id, config) async {
        if (!Hive.isBoxOpen(Boxes.program)) return;
        await EquipmentRepository(
          HiveProfileKv(
            Hive.box<String>(Boxes.program),
            prefix: profilePrefix(id),
          ),
        ).save(config);
      },
    );

/// true si le profil a déjà choisi son matériel (sinon : « tout le matériel »,
/// ce qui ne change aucun exercice).
final equipmentConfiguredProvider = Provider<bool>(
  (ref) => ref.watch(equipmentRepositoryProvider).load() != null,
);

/// Configuration matériel du profil actif (Maison / Parc + choix).
class EquipmentNotifier extends Notifier<EquipmentConfig> {
  @override
  EquipmentConfig build() =>
      ref.watch(equipmentRepositoryProvider).load() ?? EquipmentConfig.legacy;

  Future<void> _set(EquipmentConfig next) async {
    state = next;
    await ref.read(equipmentRepositoryProvider).save(next);
  }

  /// Bascule Maison <-> Parc en un tap.
  Future<void> setActive(String setupId) =>
      _set(state.copyWith(active: setupId == SetupId.park ? 'park' : 'home'));

  /// Coche / décoche un équipement du jeu actif.
  Future<void> toggle(Gear g) =>
      _set(state.withSetup(state.active, state.activeSetup.toggle(g)));

  Future<void> setBandLevel(BandLevel level) => _set(
    state.withSetup(state.active, state.activeSetup.withBandLevel(level)),
  );

  /// Variante choisie à la main pour un exercice / une étape (null : auto).
  Future<void> choose(String key, String? variantId) =>
      _set(state.withChoice(key, variantId));

  /// Remplace toute la configuration (import d'une sauvegarde).
  Future<void> replace(EquipmentConfig config) => _set(config);
}

final equipmentProvider = NotifierProvider<EquipmentNotifier, EquipmentConfig>(
  EquipmentNotifier.new,
);

/// Matériel du jeu actif.
final gearSetupProvider = Provider<GearSetup>(
  (ref) => ref.watch(equipmentProvider.select((c) => c.activeSetup)),
);

/// Résolveur d'adaptations : niveau + matériel actif + choix manuels.
final adaptationResolverProvider = Provider<AdaptationResolver>((ref) {
  final cfg = ref.watch(equipmentProvider);
  return AdaptationResolver(
    level: ref.watch(levelProvider),
    gear: cfg.activeSetup,
    choices: cfg.choices,
  );
});
