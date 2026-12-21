import '../../../core/storage/profile_kv.dart';
import '../domain/equipment.dart';

/// Clé additive du matériel dans le stockage du profil : `user:<id>:equipment`.
/// Aucune clé existante n'est lue ni modifiée.
const String kEquipmentKey = 'equipment';

/// Lit / écrit la configuration matériel d'un profil.
class EquipmentRepository {
  const EquipmentRepository(this._kv);

  final ProfileKv _kv;

  /// null : rien d'enregistré (profil créé avant cette fonctionnalité).
  EquipmentConfig? load() => EquipmentConfig.tryParse(_kv.read(kEquipmentKey));

  Future<void> save(EquipmentConfig config) =>
      _kv.write(kEquipmentKey, config.toJson());
}
