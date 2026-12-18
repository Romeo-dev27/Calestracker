import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../storage/storage.dart';

const _key = 'themeMode';

/// Thème choisi (Clair / Sombre / Système), mémorisé dans la box `meta`
/// (simple clé en plus : le schéma des données ne change pas).
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final raw = _box()?.get(_key);
    return ThemeMode.values.where((m) => m.name == raw).firstOrNull ??
        ThemeMode.dark;
  }

  void set(ThemeMode mode) {
    state = mode;
    _box()?.put(_key, mode.name);
  }

  /// Bascule rapide clair <-> sombre selon ce qui est affiché.
  void toggle(Brightness current) =>
      set(current == Brightness.dark ? ThemeMode.light : ThemeMode.dark);

  Box<String>? _box() =>
      Hive.isBoxOpen(Boxes.meta) ? Hive.box<String>(Boxes.meta) : null;
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
