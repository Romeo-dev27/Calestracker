import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../../../core/storage/storage.dart';
import '../../equipment/domain/equipment.dart';
import '../../equipment/presentation/equipment_providers.dart';
import '../data/profile_repository.dart';
import '../domain/profile.dart';
import '../domain/program_templates.dart';
import '../../program/data/program_repository.dart';
import '../../program/domain/program.dart';
import '../../program/domain/program_mode.dart';
import '../../program/presentation/program_mode_providers.dart';

final profileRepositoryProvider = Provider<AuthProfileRepository>(
  (ref) => LocalProfileRepository(
    meta: Hive.box<String>(Boxes.meta),
    days: Hive.box<String>(Boxes.days),
    program: Hive.box<String>(Boxes.program),
  ),
);

/// Écrit le programme initial d'un profil (remplaçable en test).
final programSeederProvider =
    Provider<Future<void> Function(String profileId, Program program)>(
      (ref) =>
          (id, program) => ProgramRepository(
            Hive.box<String>(Boxes.program),
            prefix: profilePrefix(id),
          ).save(program),
    );

class ProfilesState {
  const ProfilesState({required this.profiles, required this.activeId});
  final List<Profile> profiles;
  final String? activeId;

  Profile? get active =>
      profiles.where((p) => p.id == activeId).firstOrNull ??
      profiles.firstOrNull;
}

class ProfilesNotifier extends Notifier<ProfilesState> {
  AuthProfileRepository get _repo => ref.read(profileRepositoryProvider);

  @override
  ProfilesState build() => _read();

  ProfilesState _read() => ProfilesState(
    profiles: _repo.profiles(),
    activeId: _repo.activeProfileId(),
  );

  /// Crée un profil, initialise son programme (selon niveau + objectif) et
  /// l'active.
  Future<Profile> create({
    required String name,
    required Level level,
    required Goal goal,
    required int colorIndex,
    Program? program,
    EquipmentConfig? equipment,
    ProgramMode? programMode,
  }) async {
    final profile = await _repo.create(
      name: name,
      level: level,
      goal: goal,
      colorIndex: colorIndex,
    );
    // Le programme est écrit AVANT que le profil devienne visible : l'écran
    // Today ne voit jamais un profil sans programme.
    await ref.read(programSeederProvider)(
      profile.id,
      program ?? ProgramTemplates.build(level, goal),
    );
    // Matériel choisi à la création (clé additive `user:<id>:equipment`).
    if (equipment != null) {
      await ref.read(equipmentSeederProvider)(profile.id, equipment);
    }
    // Mode de programme choisi à la création (clé `user:<id>:program_mode`).
    if (programMode != null) {
      await ref.read(programModeSeederProvider)(profile.id, programMode);
    }
    state = _read();
    return profile;
  }

  Future<void> switchTo(String id) async {
    await _repo.setActive(id);
    state = _read();
  }

  Future<void> update(Profile profile) async {
    await _repo.update(profile);
    state = _read();
  }

  Future<void> delete(String id) async {
    await _repo.delete(id);
    state = _read();
  }
}

final profilesProvider = NotifierProvider<ProfilesNotifier, ProfilesState>(
  ProfilesNotifier.new,
);

/// Profil actif (null : aucun profil, l'onboarding s'affiche).
final activeProfileProvider = Provider<Profile?>(
  (ref) => ref.watch(profilesProvider).active,
);

/// Préfixe Hive du profil actif. Tous les repositories en dépendent : changer
/// de profil reconstruit donc tout l'état (jour, programme, progression...).
final profilePrefixProvider = Provider<String>(
  (ref) => profilePrefix(
    ref.watch(activeProfileProvider.select((p) => p?.id)) ?? 'none',
  ),
);

/// Niveau du profil actif : pilote l'expérience adaptative (Skills, Today).
/// Sans profil, on garde l'interface « Avancé » d'origine.
final levelProvider = Provider<Level>(
  (ref) =>
      ref.watch(activeProfileProvider.select((p) => p?.level)) ??
      Level.advanced,
);
