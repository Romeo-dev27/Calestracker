import 'dart:convert';

import 'package:hive/hive.dart';

import '../../../core/security/sanitize.dart';
import '../domain/profile.dart';

/// Frontière « comptes » de l'app. Aujourd'hui : profils locaux (Hive).
/// Demain : une implémentation Supabase / Firebase peut remplacer
/// [LocalProfileRepository] sans toucher à l'UI ni aux providers.
abstract class AuthProfileRepository {
  List<Profile> profiles();
  String? activeProfileId();
  Future<Profile> create({
    required String name,
    required Level level,
    required Goal goal,
    required int colorIndex,
  });
  Future<void> update(Profile profile);
  Future<void> setActive(String id);

  /// Supprime le profil ET toutes ses données ; retourne l'id du profil
  /// devenu actif (null s'il ne reste aucun profil).
  Future<String?> delete(String id);
}

/// Profils stockés dans la box `meta` (liste JSON + profil actif).
/// Les données d'un profil vivent sous le préfixe `user:<id>:`.
class LocalProfileRepository implements AuthProfileRepository {
  LocalProfileRepository({
    required Box<String> meta,
    required Box<String> days,
    required Box<String> program,
  }) : _meta = meta,
       _days = days,
       _program = program;

  final Box<String> _meta;
  final Box<String> _days;
  final Box<String> _program;

  @override
  List<Profile> profiles() {
    final raw = _meta.get('profiles');
    if (raw == null) return const [];
    try {
      return [
        for (final p in jsonDecode(raw) as List)
          Profile.fromJson(Map<String, dynamic>.from(p as Map)),
      ];
    } catch (_) {
      return const [];
    }
  }

  @override
  String? activeProfileId() {
    final id = _meta.get('activeProfile');
    final all = profiles();
    if (all.isEmpty) return null;
    return all.any((p) => p.id == id) ? id : all.first.id;
  }

  Future<void> _write(List<Profile> all) =>
      _meta.put('profiles', jsonEncode([for (final p in all) p.toJson()]));

  @override
  Future<Profile> create({
    required String name,
    required Level level,
    required Goal goal,
    required int colorIndex,
  }) async {
    final all = profiles();
    var id = 'p${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    while (all.any((p) => p.id == id)) {
      id = '${id}x';
    }
    final profile = Profile(
      id: id,
      name: _cleanName(name),
      level: level,
      goal: goal,
      colorIndex: colorIndex,
      createdAt: DateTime.now(),
    );
    await _write([...all, profile]);
    await setActive(id);
    return profile;
  }

  @override
  Future<void> update(Profile profile) {
    final clean = profile.copyWith(name: _cleanName(profile.name));
    return _write([for (final p in profiles()) p.id == clean.id ? clean : p]);
  }

  /// Nom de profil nettoyé (invisible / contrôle retirés, 24 caractères max).
  static String _cleanName(String name) {
    final s = sanitizeText(name, maxLength: 24);
    return s.isEmpty ? 'Athlète' : s;
  }

  @override
  Future<void> setActive(String id) => _meta.put('activeProfile', id);

  @override
  Future<String?> delete(String id) async {
    final prefix = 'user:$id:';
    await _days.deleteAll(_days.keys.where((k) => '$k'.startsWith(prefix)));
    await _program.deleteAll(
      _program.keys.where((k) => '$k'.startsWith(prefix)),
    );
    final rest = profiles().where((p) => p.id != id).toList();
    await _write(rest);
    if (rest.isEmpty) {
      await _meta.delete('activeProfile');
      return null;
    }
    if (_meta.get('activeProfile') == id) {
      await setActive(rest.first.id);
    }
    return activeProfileId();
  }
}
