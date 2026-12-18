import 'dart:convert';

import 'package:hive/hive.dart';

import '../domain/day_log.dart';

/// Accès au journal des jours (interface : permet un faux stockage en test).
abstract class DayStore {
  DayLog load(String date);
  Map<String, DayLog> loadAll();
  Future<void> save(DayLog log);
}

/// Un jour = une entrée Hive "day:YYYY-MM-DD" contenant du JSON.
class DayRepository implements DayStore {
  DayRepository(this._box);

  final Box<String> _box;

  static String keyFor(String date) => 'day:$date';

  static String encode(DayLog log) => jsonEncode(log.toJson());

  @override
  DayLog load(String date) {
    final raw = _box.get(keyFor(date));
    if (raw == null) return DayLog(date: date);
    try {
      return DayLog.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (_) {
      return DayLog(date: date);
    }
  }

  @override
  Map<String, DayLog> loadAll() => {
    for (final key in _box.keys.cast<String>().where(
      (k) => k.startsWith('day:'),
    ))
      key.substring(4): load(key.substring(4)),
  };

  @override
  Future<void> save(DayLog log) => _box.put(keyFor(log.date), encode(log));
}
