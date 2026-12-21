import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand.dart';
import '../domain/profile.dart';
import 'pin/pin_dialogs.dart';
import 'profile_providers.dart';
import 'profile_switcher.dart';

/// Gestion des profils : activer, modifier, supprimer, en ajouter.
class ProfilesScreen extends ConsumerWidget {
  const ProfilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(profilesProvider);
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: Backdrop()),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Retour',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(LucideIcons.arrowLeft),
                        ),
                        Text(
                          'PROFILS',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Chaque profil a son programme, ses stats et ses records. '
                      'Les données ne se mélangent jamais.',
                      style: TextStyle(color: context.pal.muted),
                    ),
                    const SizedBox(height: 20),
                    for (final profile in state.profiles)
                      ProfileTile(
                        key: Key('manage-${profile.id}'),
                        profile: profile,
                        active: profile.id == state.active?.id,
                        onTap: () => ref
                            .read(profilesProvider.notifier)
                            .switchTo(profile.id),
                        trailing: PopupMenuButton<String>(
                          tooltip: 'Actions',
                          onSelected: (v) => switch (v) {
                            'edit' => _edit(context, ref, profile),
                            _ => _delete(context, ref, profile),
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text('Modifier'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Supprimer'),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      key: const Key('new-profile'),
                      onPressed: () => openNewProfile(context),
                      icon: const Icon(LucideIcons.userPlus, size: 18),
                      label: const Text('Nouveau profil'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Profile profile,
  ) async {
    final updated = await showDialog<Profile>(
      context: context,
      builder: (_) => _EditDialog(profile: profile),
    );
    if (updated != null) {
      await ref.read(profilesProvider.notifier).update(updated);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Profile profile,
  ) async {
    // Profil protégé : son PIN est exigé avant toute suppression.
    if (!await confirmProfilePin(
      context,
      ref,
      profile,
      title: 'Code PIN du profil',
    )) {
      return;
    }
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Supprimer « ${profile.name} » ?'),
        content: const Text(
          'Toutes les données de ce profil (jours, programme, progression) '
          'seront effacées définitivement. Exporte-les avant si besoin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            key: const Key('confirm-delete-profile'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(profilesProvider.notifier).delete(profile.id);
      // Dernier profil supprimé : l'accueil (onboarding) reprend la main.
      if (context.mounted && ref.read(profilesProvider).profiles.isEmpty) {
        Navigator.of(context).pop();
      }
    }
  }
}

class _EditDialog extends StatefulWidget {
  const _EditDialog({required this.profile});
  final Profile profile;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _name = TextEditingController(text: widget.profile.name);
  late Level _level = widget.profile.level;
  late Goal _goal = widget.profile.goal;
  late int _color = widget.profile.colorIndex;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Modifier le profil'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('edit-profile-name'),
              controller: _name,
              maxLength: 24,
              decoration: const InputDecoration(labelText: 'Nom'),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final l in Level.values)
                  ChoiceChip(
                    label: Text(l.label),
                    selected: l == _level,
                    onSelected: (_) => setState(() => _level = l),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in Goal.values)
                  ChoiceChip(
                    label: Text(g.label),
                    selected: g == _goal,
                    onSelected: (_) => setState(() => _goal = g),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              children: [
                for (var i = 0; i < kAvatarColors.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => _color = i),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: kAvatarColors[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: i == _color
                              ? context.pal.text
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          key: const Key('save-profile'),
          onPressed: () {
            final name = _name.text.trim();
            Navigator.pop(
              context,
              widget.profile.copyWith(
                name: name.isEmpty ? widget.profile.name : name,
                level: _level,
                goal: _goal,
                colorIndex: _color,
              ),
            );
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
