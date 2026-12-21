import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../profile_providers.dart';
import 'pin_dialogs.dart';
import 'pin_providers.dart';

/// Contenu de la section « Protection du profil » (onglet Plus).
class PinControls extends ConsumerWidget {
  const PinControls({super.key});

  void _say(BuildContext context, String msg) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _set(BuildContext context, WidgetRef ref) async {
    final profile = ref.read(activeProfileProvider);
    if (profile == null) return;
    if (profile.isLocked && !await confirmProfilePin(context, ref, profile)) {
      return;
    }
    if (!context.mounted) return;
    final pin = await chooseNewPin(context);
    if (pin == null) return;
    await setProfilePin(ref, profile, pin);
    if (context.mounted) _say(context, 'Code PIN enregistré.');
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final profile = ref.read(activeProfileProvider);
    if (profile == null || !profile.isLocked) return;
    if (!await confirmProfilePin(context, ref, profile)) return;
    await setProfilePin(ref, profile, null);
    if (context.mounted) _say(context, 'Code PIN retiré.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locked =
        ref.watch(activeProfileProvider.select((p) => p?.isLocked)) ?? false;
    if (!locked) {
      return SizedBox(
        width: double.infinity,
        height: 48,
        child: OutlinedButton.icon(
          key: const Key('pin-set'),
          onPressed: () => _set(context, ref),
          icon: const Icon(LucideIcons.lockKeyhole, size: 18),
          label: const Text('Définir un code PIN'),
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 48,
            child: OutlinedButton(
              key: const Key('pin-change'),
              onPressed: () => _set(context, ref),
              child: const Text('Modifier le PIN'),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: 48,
            child: TextButton(
              key: const Key('pin-remove'),
              onPressed: () => _remove(context, ref),
              child: const Text('Retirer'),
            ),
          ),
        ),
      ],
    );
  }
}
