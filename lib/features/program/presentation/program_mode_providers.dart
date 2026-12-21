import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../../../core/storage/profile_kv.dart';
import '../../../core/storage/storage.dart';
import '../data/program_mode_repository.dart';
import '../domain/program_mode.dart';

final programModeRepositoryProvider = Provider<ProgramModeRepository>(
  (ref) => ProgramModeRepository(ref.watch(profileKvProvider)),
);

/// Écrit le mode d'un nouveau profil (remplaçable en test). Sans Hive, rien.
final programModeSeederProvider =
    Provider<Future<void> Function(String profileId, ProgramMode mode)>(
      (ref) => (id, mode) async {
        if (!Hive.isBoxOpen(Boxes.program)) return;
        await ProgramModeRepository(
          HiveProfileKv(
            Hive.box<String>(Boxes.program),
            prefix: profilePrefix(id),
          ),
        ).save(mode);
      },
    );

/// Mode du profil actif. Changer de mode ne touche à AUCUNE donnée de suivi :
/// seule cette clé change.
class ProgramModeNotifier extends Notifier<ProgramMode> {
  @override
  ProgramMode build() =>
      ref.watch(programModeRepositoryProvider).load() ?? ProgramMode.hybrid;

  Future<void> set(ProgramMode mode) async {
    state = mode;
    await ref.read(programModeRepositoryProvider).save(mode);
  }
}

final programModeProvider = NotifierProvider<ProgramModeNotifier, ProgramMode>(
  ProgramModeNotifier.new,
);
