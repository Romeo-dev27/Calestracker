import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../domain/profile.dart';
import 'onboarding_screen.dart';
import 'profile_providers.dart';
import 'profiles_screen.dart';

/// Ouvre le formulaire « Nouveau profil » en plein écran.
void openNewProfile(BuildContext context) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => const OnboardingScreen(canCancel: true),
    ),
  );
}

/// Ouvre la page de gestion des profils.
void openProfiles(BuildContext context) {
  Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => const ProfilesScreen()));
}

/// Sélecteur rapide de profil (feuille du bas).
Future<void> showProfileSwitcher(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    backgroundColor: context.pal.surface,
    builder: (ctx) => const _SwitcherSheet(),
  );
}

class _SwitcherSheet extends ConsumerWidget {
  const _SwitcherSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final state = ref.watch(profilesProvider);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('PROFILS', style: displayStyle(26, color: p.text)),
            const SizedBox(height: 10),
            for (final profile in state.profiles)
              ProfileTile(
                key: Key('switch-${profile.id}'),
                profile: profile,
                active: profile.id == state.active?.id,
                onTap: () {
                  HapticFeedback.selectionClick();
                  ref.read(profilesProvider.notifier).switchTo(profile.id);
                  Navigator.of(context).pop();
                },
              ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                openNewProfile(context);
              },
              icon: const Icon(LucideIcons.userPlus, size: 18),
              label: const Text('Nouveau profil'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                openProfiles(context);
              },
              child: const Text('Gérer les profils'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ligne de profil : avatar, nom, niveau · objectif, coche si actif.
class ProfileTile extends StatelessWidget {
  const ProfileTile({
    super.key,
    required this.profile,
    required this.active,
    this.onTap,
    this.trailing,
  });

  final Profile profile;
  final bool active;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: active ? p.accentSoft : p.surfaceHigh,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ProfileAvatar(
                  initial: profile.initial,
                  color: profile.color,
                  size: 42,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        '${profile.level.label} · ${profile.goal.label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (active)
                  Icon(LucideIcons.circleCheck, color: p.accentText, size: 20),
                if (trailing != null) trailing!,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
