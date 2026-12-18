import 'dart:convert';

import 'package:hive/hive.dart';

/// Id du profil créé par la migration (les données historiques).
const String kDefaultProfileId = 'default';

/// Nom du profil créé par la migration.
const String kDefaultProfileName = 'Moi';

/// Migre les données vers le schéma courant, sans jamais rien perdre :
///  - tout est d'abord COPIÉ vers les nouvelles clés ;
///  - la version n'est mise à jour qu'ensuite ;
///  - les anciennes clés ne sont supprimées qu'à la toute fin.
/// Si l'app est interrompue en route, la migration est simplement rejouée
/// (elle est idempotente).
Future<void> runMigrations({
  required Box<String> meta,
  required Box<String> days,
  required Box<String> program,
  int target = 2,
  DateTime? now,
}) async {
  final stored = int.tryParse(meta.get('schemaVersion') ?? '');
  if (stored != null && stored >= target) return;

  final legacyDays = days.keys
      .cast<String>()
      .where((k) => k.startsWith('day:'))
      .toList();
  final hasLegacyProgram =
      program.containsKey('program') || program.containsKey('skill-progress');
  final isFreshInstall =
      stored == null && legacyDays.isEmpty && !hasLegacyProgram;

  if (isFreshInstall) {
    // Rien à migrer : l'onboarding créera le premier profil.
    await meta.put('schemaVersion', '$target');
    return;
  }

  const prefix = 'user:$kDefaultProfileId:';
  // 1. Copie (ne remplace jamais une donnée déjà présente côté profil).
  final copies = <String, String>{
    for (final k in legacyDays)
      if (!days.containsKey('$prefix$k')) '$prefix$k': days.get(k)!,
  };
  await days.putAll(copies);
  final programCopies = <String, String>{
    for (final k in const ['program', 'skill-progress'])
      if (program.containsKey(k) && !program.containsKey('$prefix$k'))
        '$prefix$k': program.get(k)!,
  };
  await program.putAll(programCopies);

  // 2. Profil par défaut (créé une seule fois).
  if (!meta.containsKey('profiles')) {
    await meta.put(
      'profiles',
      jsonEncode([
        {
          'id': kDefaultProfileId,
          'name': kDefaultProfileName,
          'level': 'advanced',
          'goal': 'pull',
          'color': 0,
          'createdAt': (now ?? DateTime.now()).toIso8601String(),
        },
      ]),
    );
  }
  if (!meta.containsKey('activeProfile')) {
    await meta.put('activeProfile', kDefaultProfileId);
  }

  // 3. Version à jour, puis nettoyage des anciennes clés.
  await meta.put('schemaVersion', '$target');
  await days.deleteAll(legacyDays);
  await program.deleteAll(
    ['program', 'skill-progress'].where(program.containsKey),
  );
}
