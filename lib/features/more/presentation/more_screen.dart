import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/file_saver.dart';
import '../../backup/domain/backup.dart';
import '../../backup/presentation/backup_providers.dart';
import '../../share/presentation/share_screen.dart';
import '../../skills/presentation/skills_providers.dart';
import '../../today/presentation/today_providers.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text('Plus', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Partager', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                const Text(
                  'Crée une carte récapitulative (format story 1080 × 1920) à poster.',
                  style: TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton(
                          key: const Key('share-day'),
                          onPressed: () => _openShare(context, ShareKind.day),
                          child: const Text('Carte du jour'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          key: const Key('share-week'),
                          onPressed: () => _openShare(context, ShareKind.week),
                          child: const Text('Carte de la semaine'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sauvegarde', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                const Text(
                  'Tes données restent sur cet appareil. Exporte-les régulièrement dans un fichier JSON.',
                  style: TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: () => _export(context, ref),
                    icon: const Icon(LucideIcons.download, size: 18),
                    label: const Text('Exporter (JSON)'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: () => _import(context, ref),
                    icon: const Icon(LucideIcons.upload, size: 18),
                    label: const Text('Importer (JSON)'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _openShare(BuildContext context, ShareKind kind) {
    // Navigator racine : la page de partage s'affiche en plein écran.
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute<void>(builder: (_) => ShareScreen(initial: kind)));
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final data = ref.read(backupRepositoryProvider).export();
    final bytes = Uint8List.fromList(utf8.encode(data.toJsonString()));
    final name = 'calisthenics-2027-${dayKey(DateTime.now())}.json';
    try {
      final saved = await saveBytes(
        fileName: name,
        bytes: bytes,
        extension: 'json',
        dialogTitle: 'Exporter la sauvegarde',
      );
      if (saved) {
        _say(messenger, 'Sauvegarde exportée (${data.days.length} jours).');
      }
    } catch (e) {
      _say(messenger, 'Export impossible : $e');
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final BackupData data;
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      final bytes = result?.files.single.bytes;
      if (bytes == null) return; // annulé
      data = BackupData.parse(utf8.decode(bytes));
    } on BackupException catch (e) {
      _say(messenger, e.message);
      return;
    } catch (e) {
      _say(messenger, 'Import impossible : $e');
      return;
    }
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remplacer tes données ?'),
        content: Text(
          'Cette sauvegarde contient ${data.days.length} jours. Elle va remplacer toutes les données actuelles de l\'app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remplacer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(backupRepositoryProvider).replaceWith(data);
    ref.invalidate(programProvider);
    ref.invalidate(todayProvider);
    ref.invalidate(skillProgressProvider);
    _say(messenger, 'Import terminé (${data.days.length} jours).');
  }

  void _say(ScaffoldMessengerState messenger, String msg) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }
}
