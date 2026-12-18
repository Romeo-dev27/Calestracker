import 'package:hive_flutter/hive_flutter.dart';

/// Noms des boxes Hive. Chaque valeur est une chaîne JSON.
abstract final class Boxes {
  static const days = 'days'; // clés "day:YYYY-MM-DD"
  static const program = 'program'; // programme (skills, exercices, discipline)
  static const meta = 'meta'; // schemaVersion, réglages
}

/// Version courante du format de données (pour les migrations futures).
const int kSchemaVersion = 1;

Future<void> initStorage() async {
  await Hive.initFlutter();
  await Hive.openBox<String>(Boxes.days);
  await Hive.openBox<String>(Boxes.program);
  final meta = await Hive.openBox<String>(Boxes.meta);
  // Ne jamais écraser une version existante : les migrations la feront évoluer.
  if (!meta.containsKey('schemaVersion')) {
    await meta.put('schemaVersion', '$kSchemaVersion');
  }
}
