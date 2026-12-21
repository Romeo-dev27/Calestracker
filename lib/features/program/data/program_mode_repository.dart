import '../../../core/storage/profile_kv.dart';
import '../domain/program_mode.dart';

/// Clé additive : `user:<id>:program_mode`. Aucune donnée existante n'est lue
/// ni modifiée ; absente = Hybride.
const String kProgramModeKey = 'program_mode';

class ProgramModeRepository {
  const ProgramModeRepository(this._kv);

  final ProfileKv _kv;

  /// null : rien d'enregistré (profil créé avant cette fonctionnalité).
  ProgramMode? load() => ProgramMode.tryParse(_kv.read(kProgramModeKey));

  Future<void> save(ProgramMode mode) => _kv.write(kProgramModeKey, mode.id);
}
