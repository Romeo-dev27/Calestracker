import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../../features/profile/presentation/profile_providers.dart';
import 'storage.dart';

/// Petit stockage clé / valeur JSON, isolé par profil.
///
/// Les nouvelles fonctionnalités (badges, rappels, coach...) y rangent leurs
/// réglages sous `user:<id>:<clé>`, dans la box `program` : la suppression
/// d'un profil les efface donc avec le reste, et aucune donnée existante
/// n'est modifiée (clés purement additives).
abstract class ProfileKv {
  Object? read(String key);
  Future<void> write(String key, Object? value);
}

class HiveProfileKv implements ProfileKv {
  HiveProfileKv(this._box, {required this.prefix});

  final Box<String> _box;
  final String prefix;

  @override
  Object? read(String key) {
    final raw = _box.get('$prefix$key');
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null; // donnée illisible : ignorée, jamais écrasée en lecture
    }
  }

  @override
  Future<void> write(String key, Object? value) => value == null
      ? _box.delete('$prefix$key')
      : _box.put('$prefix$key', jsonEncode(value));
}

/// Stockage en mémoire (tests, ou Hive indisponible).
class MemoryProfileKv implements ProfileKv {
  final Map<String, Object?> data = {};

  @override
  Object? read(String key) => data[key];

  @override
  Future<void> write(String key, Object? value) async {
    if (value == null) {
      data.remove(key);
    } else {
      // Aller-retour JSON : mêmes types qu'avec Hive.
      data[key] = jsonDecode(jsonEncode(value));
    }
  }
}

final profileKvProvider = Provider<ProfileKv>((ref) {
  final prefix = ref.watch(profilePrefixProvider);
  if (!Hive.isBoxOpen(Boxes.program)) return MemoryProfileKv();
  return HiveProfileKv(Hive.box<String>(Boxes.program), prefix: prefix);
});
