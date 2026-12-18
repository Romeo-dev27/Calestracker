import 'package:hive_flutter/hive_flutter.dart';

import 'migrations.dart';

/// Noms des boxes Hive. Chaque valeur est une chaîne JSON.
abstract final class Boxes {
  static const days = 'days'; // clés « user:ID:day:AAAA-MM-JJ »
  static const program =
      'program'; // « user:ID:program », « user:ID:skill-progress »
  static const meta = 'meta'; // schemaVersion, réglages, profils
}

/// Version courante du format de données.
///  1 : clés sans profil (`day:AAAA-MM-JJ`, `program`, `skill-progress`).
///  2 : données isolées par profil (`user:ID:...`) + liste des profils.
const int kSchemaVersion = 2;

/// Préfixe de toutes les clés d'un profil.
String profilePrefix(String profileId) => 'user:$profileId:';

Future<void> initStorage() async {
  await Hive.initFlutter();
  final days = await Hive.openBox<String>(Boxes.days);
  final program = await Hive.openBox<String>(Boxes.program);
  final meta = await Hive.openBox<String>(Boxes.meta);
  await runMigrations(meta: meta, days: days, program: program);
}
