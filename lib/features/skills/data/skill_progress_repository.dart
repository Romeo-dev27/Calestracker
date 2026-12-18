import 'dart:convert';

import 'package:hive/hive.dart';

import '../domain/skill_progress.dart';

/// Accès à la progression des figures (interface : faux stockage en test).
abstract class SkillProgressStore {
  SkillProgress load();
  Future<void> save(SkillProgress p);
}

/// Stocké dans la box "program" sous la clé "skill-progress" (JSON).
class SkillProgressRepository implements SkillProgressStore {
  SkillProgressRepository(this._box);

  final Box<String> _box;
  static const _key = 'skill-progress';

  @override
  SkillProgress load() {
    final raw = _box.get(_key);
    if (raw == null) return const SkillProgress();
    try {
      return SkillProgress.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return const SkillProgress();
    }
  }

  @override
  Future<void> save(SkillProgress p) => _box.put(_key, jsonEncode(p.toJson()));
}
