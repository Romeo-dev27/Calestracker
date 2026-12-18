import 'dart:convert';

import 'package:hive/hive.dart';

import '../domain/program.dart';

/// Lit / écrit le programme. Au premier lancement, enregistre les valeurs par
/// défaut ; ensuite ne touche jamais aux données existantes.
/// Accès au programme (interface : permet un faux stockage en test).
abstract class ProgramStore {
  Program load();
}

class ProgramRepository implements ProgramStore {
  ProgramRepository(this._box);

  final Box<String> _box;
  static const _key = 'program';

  @override
  Program load() {
    final raw = _box.get(_key);
    if (raw != null) {
      try {
        return Program.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map),
        );
      } catch (_) {
        // JSON illisible : on garde la donnée brute, on retombe sur les défauts
        // en mémoire sans l'écraser.
        return Program.defaults;
      }
    }
    save(Program.defaults);
    return Program.defaults;
  }

  Future<void> save(Program p) => _box.put(_key, jsonEncode(p.toJson()));
}
