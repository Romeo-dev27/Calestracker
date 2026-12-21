import 'dart:convert';

import '../../../core/storage/storage.dart';
import '../../equipment/domain/equipment.dart';
import '../../program/domain/program.dart';
import '../../program/domain/program_mode.dart';
import '../../skills/domain/skill_progress.dart';
import '../../today/domain/day_log.dart';
import 'backup_validator.dart';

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
    this.equipment,
    this.programMode,
  });

  /// Matériel du profil (null : sauvegarde ancienne, ou profil sans réglage).
  final EquipmentConfig? equipment;

  /// Mode de programme (null : sauvegarde ancienne, le mode actuel est gardé).
  final ProgramMode? programMode;

  final Program program;
  final List<DayLog> days;
  final SkillProgress skillProgress;

  static const appId = 'calisthenics-2027';

  String toJsonString({DateTime? now}) =>
      const JsonEncoder.withIndent('  ').convert({
        'app': appId,
        'schemaVersion': kSchemaVersion,
        'exportedAt': (now ?? DateTime.now()).toIso8601String(),
        'program': program.toJson(),
        'skillProgress': skillProgress.toJson(),
        if (equipment != null) 'equipment': equipment!.toJson(),
        if (programMode != null) 'programMode': programMode!.id,
        'days': (days.toList()..sort((a, b) => a.date.compareTo(b.date)))
            .map((d) => d.toJson())
            .toList(),
      });

  /// Lit et valide tout le fichier AVANT que quoi que ce soit soit modifié :
  /// taille, JSON, schéma, types, bornes numériques et textes (voir
  /// `backup_validator.dart`). Ne lève jamais autre chose que
  /// [BackupException].
  static BackupData parse(String source) {
    if (source.length > BackupLimits.maxBytes) {
      throw const BackupException(
        'Fichier trop volumineux (5 Mo maximum) : ce n\'est pas une sauvegarde valide.',
      );
    }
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
      final program = validateProgram(root['program']);
      final rawDays = root['days'];
      if (rawDays is! List) {
        throw const FormatException('Jours : liste attendue.');
      }
      if (rawDays.length > BackupLimits.maxDays) {
        throw const FormatException('Trop de jours dans la sauvegarde.');
      }
      final seen = <String>{};
      final days = <DayLog>[];
      for (final raw in rawDays) {
        final day = validateDay(raw);
        if (!seen.add(day.date)) {
          throw BackupException(
            'Jour en double dans la sauvegarde : ${day.date}.',
          );
        }
        days.add(day);
      }
      // Absent des sauvegardes plus anciennes : progression vide.
      final progress = validateSkillProgress(root['skillProgress']);
      final equipment = validateEquipment(root['equipment']);
      return BackupData(
        program: program,
        days: days,
        skillProgress: progress,
        equipment: equipment,
        programMode: ProgramMode.tryParse(root['programMode']),
      );
    } on BackupException {
      rethrow;
    } on FormatException catch (e) {
      throw BackupException('Sauvegarde refusée. ${e.message}');
    } catch (_) {
      throw const BackupException('La sauvegarde est incomplète ou corrompue.');
    }
  }
}
