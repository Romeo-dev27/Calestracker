import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/ui.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/file_saver.dart';
import '../../backup/domain/backup.dart';
import '../../backup/domain/backup_validator.dart';
import '../../equipment/domain/equipment.dart';
import '../../equipment/presentation/equipment_providers.dart';
import '../../equipment/presentation/equipment_screen.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../profile/presentation/pin/pin_section.dart';
import '../../profile/presentation/profile_switcher.dart';
import '../../reminders/presentation/reminders_controls.dart';
import '../../program/presentation/program_editor_screen.dart';
import '../../program/presentation/program_mode_providers.dart';
import '../../program/presentation/program_mode_selector.dart';
import '../../stats/presentation/stats_providers.dart';
import '../../backup/presentation/backup_providers.dart';
import '../../share/presentation/share_screen.dart';
import '../../skills/presentation/skills_providers.dart';
import '../../today/presentation/today_providers.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final mode = ref.watch(themeModeProvider);
    final profile = ref.watch(activeProfileProvider);
    final equipment = ref.watch(equipmentProvider);
    final programMode = ref.watch(programModeProvider);
    return PageBody(
      title: 'Plus',
      subtitle: 'Profil, programme et réglages',
      children: [
        Bento(
          items: [
            if (profile != null)
              BentoItem(
                _Section(
                  icon: LucideIcons.user,
                  title: 'Profil',
                  subtitle:
                      '${profile.name} · ${profile.level.label} · ${profile.goal.label}',
                  child: Row(
                    children: [
                      ProfileAvatar(
                        initial: profile.initial,
                        color: profile.color,
                        size: 48,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: FilledButton(
                            key: const Key('switch-profile'),
                            onPressed: () => showProfileSwitcher(context),
                            child: const Text('Changer'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            key: const Key('manage-profiles'),
                            onPressed: () => openProfiles(context),
                            child: const Text('Gérer'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                weight: 1.6,
              ),
            BentoItem(
              _Section(
                icon: LucideIcons.listChecks,
                title: 'Programme',
                subtitle:
                    'Ajoute, modifie ou réorganise tes figures, exercices et habitudes.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ProgramModeSelector(
                      value: programMode,
                      onChanged: (m) =>
                          ref.read(programModeProvider.notifier).set(m),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        key: const Key('edit-program'),
                        onPressed: () => openProgramEditor(context),
                        icon: const Icon(LucideIcons.pencil, size: 18),
                        label: const Text('Modifier mon programme'),
                      ),
                    ),
                  ],
                ),
              ),
              weight: 3.0,
            ),
            BentoItem(
              _Section(
                icon: LucideIcons.dumbbell,
                title: 'Mon matériel',
                subtitle:
                    '${SetupId.label(equipment.active)} · ${equipment.activeSetup.gear.length} élément${equipment.activeSetup.gear.length > 1 ? 's' : ''}. Tes exercices s\'adaptent à ce que tu as.',
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    key: const Key('edit-equipment'),
                    onPressed: () => openEquipment(context),
                    icon: const Icon(LucideIcons.pencil, size: 18),
                    label: const Text('Modifier mon matériel'),
                  ),
                ),
              ),
              weight: 2.0,
            ),
            const BentoItem(
              _Section(
                icon: LucideIcons.bellRing,
                title: 'Rappels d\'entraînement',
                subtitle:
                    'Choisis tes jours et ton heure : un rappel discret, propre à ce profil.',
                child: RemindersControls(),
              ),
              weight: 3.4,
            ),
            BentoItem(
              _Section(
                icon: LucideIcons.palette,
                title: 'Apparence',
                subtitle: 'Clair, sombre, ou selon ton système.',
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    key: const Key('theme-selector'),
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(LucideIcons.sun, size: 16),
                        label: Text('Clair'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(LucideIcons.moon, size: 16),
                        label: Text('Sombre'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(LucideIcons.monitor, size: 16),
                        label: Text('Système'),
                      ),
                    ],
                    selected: {mode},
                    onSelectionChanged: (v) =>
                        ref.read(themeModeProvider.notifier).set(v.first),
                  ),
                ),
              ),
              weight: 1.8,
            ),
            BentoItem(
              _Section(
                icon: LucideIcons.share2,
                title: 'Partager',
                subtitle:
                    'Crée une carte récapitulative (format story 1080 × 1920) à poster.',
                child: Row(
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
              ),
              weight: 2.0,
            ),
            BentoItem(
              _Section(
                icon: LucideIcons.hardDrive,
                title: 'Sauvegarde du profil',
                subtitle:
                    'Exporte et importe les données de « ${profile?.name ?? 'ce profil'} » uniquement. Tout reste sur cet appareil.',
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          onPressed: () => _export(context, ref),
                          icon: const Icon(LucideIcons.download, size: 18),
                          label: const Text('Exporter'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: () => _import(context, ref),
                          icon: const Icon(LucideIcons.upload, size: 18),
                          label: const Text('Importer'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              weight: 2.0,
            ),
            if (profile != null)
              BentoItem(
                _Section(
                  icon: LucideIcons.lockKeyhole,
                  title: 'Protection du profil',
                  subtitle: profile.isLocked
                      ? 'Un code PIN protège « ${profile.name} ». Il est demandé à l\'ouverture et au changement de profil.'
                      : 'Optionnel : un code PIN à 4 chiffres, demandé à l\'ouverture et au changement de profil.',
                  child: const PinControls(),
                ),
                weight: 2.4,
              ),
            BentoItem(
              _Section(
                icon: LucideIcons.info,
                leading: const BrandMark(),
                title: 'À propos',
                subtitle: 'Calestracker · programme calisthenics 2027',
                child: Text(
                  'Application hors-ligne : aucune donnée n\'est envoyée '
                  'sur un serveur. Version 2.0.',
                  style: TextStyle(color: p.muted, fontSize: 13),
                ),
              ),
              weight: 1.4,
            ),
          ],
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
    final who = (ref.read(activeProfileProvider)?.name ?? 'profil')
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    final name = 'calestracker-$who-${dayKey(DateTime.now())}.json';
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
      final file = result?.files.single;
      final bytes = file?.bytes;
      if (file == null || bytes == null) return; // annulé
      if (file.size > BackupLimits.maxBytes ||
          bytes.length > BackupLimits.maxBytes) {
        throw const BackupException(
          'Fichier trop volumineux (5 Mo maximum) : import annulé.',
        );
      }
      final String text;
      try {
        text = utf8.decode(bytes);
      } on FormatException {
        throw const BackupException(
          'Fichier illisible : encodage invalide, import annulé.',
        );
      }
      data = BackupData.parse(text);
    } on BackupException catch (e) {
      _say(messenger, e.message);
      return;
    } catch (_) {
      _say(messenger, 'Import impossible : fichier non pris en charge.');
      return;
    }
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remplacer tes données ?'),
        content: Text(
          'Cette sauvegarde contient ${data.days.length} jours. Elle va remplacer toutes les données du profil actuel (les autres profils ne sont pas touchés).',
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
    ref.invalidate(allDaysProvider);
    ref.invalidate(recordBaselineProvider);
    ref.invalidate(skillProgressProvider);
    ref.invalidate(equipmentProvider);
    _say(messenger, 'Import terminé (${data.days.length} jours).');
  }

  void _say(ScaffoldMessengerState messenger, String msg) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    this.leading,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final IconData icon;

  /// Remplace la pastille d'icône (ex. le logo).
  final Widget? leading;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              leading ??
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, size: 18, color: p.accentText),
                  ),
              const SizedBox(width: 12),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 10),
          Text(subtitle, style: TextStyle(color: p.muted)),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
