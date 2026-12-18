import 'package:calisthenics_app/features/skills/data/skill_progress_repository.dart';
import 'package:calisthenics_app/features/skills/domain/skill_progress.dart';
import 'package:calisthenics_app/features/profile/data/profile_repository.dart';
import 'package:calisthenics_app/features/profile/domain/profile.dart';

/// Profils en mémoire pour les tests de widgets (aucun Hive nécessaire).
class MemoryProfiles implements AuthProfileRepository {
  MemoryProfiles([List<Profile>? initial])
    : _profiles = [
        ...(initial ??
            [Profile(id: 'test', name: 'Test', createdAt: DateTime(2027))]),
      ] {
    _active = _profiles.isEmpty ? null : _profiles.first.id;
  }

  final List<Profile> _profiles;
  String? _active;

  @override
  List<Profile> profiles() => List.of(_profiles);

  @override
  String? activeProfileId() => _active;

  @override
  Future<Profile> create({
    required String name,
    required Level level,
    required Goal goal,
    required int colorIndex,
  }) async {
    final p = Profile(
      id: 'p${_profiles.length + 1}',
      name: name,
      level: level,
      goal: goal,
      colorIndex: colorIndex,
      createdAt: DateTime(2027),
    );
    _profiles.add(p);
    _active = p.id;
    return p;
  }

  @override
  Future<void> update(Profile profile) async {
    final i = _profiles.indexWhere((p) => p.id == profile.id);
    if (i >= 0) _profiles[i] = profile;
  }

  @override
  Future<void> setActive(String id) async => _active = id;

  @override
  Future<String?> delete(String id) async {
    _profiles.removeWhere((p) => p.id == id);
    _active = _profiles.isEmpty ? null : _profiles.first.id;
    return _active;
  }
}

/// Progression des figures en mémoire.
class MemorySkillProgress implements SkillProgressStore {
  SkillProgress saved = const SkillProgress();
  @override
  SkillProgress load() => saved;
  @override
  Future<void> save(SkillProgress p) async => saved = p;
}
