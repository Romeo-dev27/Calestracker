import 'dart:convert';

import '../../../core/storage/storage.dart';
import '../../program/domain/program.dart';
import '../../skills/domain/skill_progress.dart';
import '../../today/domain/day_log.dart';

/// Erreur lisible par l'utilisateur (message en français).
class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Contenu d'une sauvegarde, déjà validé.
class BackupData {
  const BackupData({
    required this.program,
    required this.days,
    this.skillProgress = const SkillProgress(),
  });

  final Program program;
  final List<DayLog> days;
  final SkillProgress skillProgress;

  static const appId = 'calisthenics-2027';
  static final _dateRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  String toJsonString({DateTime? now}) =>
      const JsonEncoder.withIndent('  ').convert({
        'app': appId,
        'schemaVersion': kSchemaVersion,
        'exportedAt': (now ?? DateTime.now()).toIso8601String(),
        'program': program.toJson(),
        'skillProgress': skillProgress.toJson(),
        'days': (days.toList()..sort((a, b) => a.date.compareTo(b.date)))
            .map((d) => d.toJson())
            .toList(),
      });

  /// Lit et valide tout le fichier AVANT que quoi que ce soit soit modifié.
  static BackupData parse(String source) {
    final Object? root;
    try {
      root = jsonDecode(source);
    } catch (_) {
      throw const BackupException(
        'Fichier illisible : ce n\'est pas du JSON valide.',
      );
    }
    if (root is! Map || root['app'] != appId) {
      throw const BackupException(
        'Ce fichier n\'est pas une sauvegarde de cette application.',
      );
    }
    final version = root['schemaVersion'];
    if (version is! int || version < 1) {
      throw const BackupException(
        'Version de sauvegarde manquante ou invalide.',
      );
    }
    if (version > kSchemaVersion) {
      throw const BackupException(
        'Cette sauvegarde vient d\'une version plus récente de l\'application. Mets l\'app à jour.',
      );
    }
    try {
      final program = Program.fromJson(
        Map<String, dynamic>.from(root['program'] as Map),
      );
      final seen = <String>{};
      final days = <DayLog>[];
      for (final raw in root['days'] as List) {
        final day = DayLog.fromJson(Map<String, dynamic>.from(raw as Map));
        if (!_dateRe.hasMatch(day.date)) {
          throw BackupException(
            'Date invalide dans la sauvegarde : "${day.date}".',
          );
        }
        if (!seen.add(day.date)) {
          throw BackupException(
            'Jour en double dans la sauvegarde : ${day.date}.',
          );
        }
        days.add(day);
      }
      // Absent des sauvegardes plus anciennes : progression vide.
      final rawProgress = root['skillProgress'];
      final progress = rawProgress == null
          ? const SkillProgress()
          : SkillProgress.fromJson(
              Map<String, dynamic>.from(rawProgress as Map),
            );
      return BackupData(program: program, days: days, skillProgress: progress);
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException('La sauvegarde est incomplète ou corrompue.');
    }
  }
}
