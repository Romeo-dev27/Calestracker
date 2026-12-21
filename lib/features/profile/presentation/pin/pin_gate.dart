import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/brand.dart';
import '../../../../core/widgets/ui.dart';
import '../profile_providers.dart';
import '../profile_switcher.dart';
import 'pin_dialogs.dart';
import 'pin_pad.dart';
import 'pin_providers.dart';

/// Écran de verrouillage d'un profil protégé par PIN.
class PinGateScreen extends ConsumerStatefulWidget {
  const PinGateScreen({super.key});

  @override
  ConsumerState<PinGateScreen> createState() => _PinGateScreenState();
}

class _PinGateScreenState extends ConsumerState<PinGateScreen> {
  String? _error;

  Future<bool> _submit(String pin) async {
    final profile = ref.read(activeProfileProvider);
    if (profile == null) return false;
    final guard = ref.read(pinGuardProvider);
    switch (guard.check(profile, pin)) {
      case PinCheck.ok:
        ref.read(unlockedProfilesProvider.notifier).unlock(profile.id);
        return true;
      case PinCheck.wrong:
        setState(() => _error = 'Code incorrect.');
        return false;
      case PinCheck.lockedOut:
        setState(
          () => _error = lockoutMessage(
            guard.remainingLock(profile.id) ?? Duration.zero,
          ),
        );
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final profile = ref.watch(activeProfileProvider);
    ref.listen(activeProfileProvider.select((x) => x?.id), (_, __) {
      if (_error != null) setState(() => _error = null);
    });
    return Scaffold(
      key: const Key('pin-gate'),
      body: Stack(
        children: [
          const Positioned.fill(child: Backdrop()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (profile != null)
                      ProfileAvatar(
                        initial: profile.initial,
                        color: profile.color,
                        size: 64,
                      ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.lockKeyhole, size: 16, color: p.muted),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            profile?.name ?? '',
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Saisis ton code PIN',
                      style: TextStyle(color: p.muted),
                    ),
                    const SizedBox(height: 24),
                    PinPad(
                      key: ValueKey(profile?.id),
                      error: _error,
                      onCompleted: _submit,
                    ),
                    const SizedBox(height: 16),
                    TextButton.icon(
                      key: const Key('pin-gate-switch'),
                      onPressed: () => showProfileSwitcher(context),
                      icon: const Icon(LucideIcons.users, size: 18),
                      label: const Text('Changer de profil'),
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
}
