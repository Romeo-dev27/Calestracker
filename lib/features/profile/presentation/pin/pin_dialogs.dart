import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/profile.dart';
import 'pin_pad.dart';
import 'pin_providers.dart';

String lockoutMessage(Duration left) =>
    'Trop d\'essais. Réessaie dans ${left.inSeconds + 1} s.';

/// Demande le PIN actuel d'un profil. Renvoie true s'il est correct.
Future<bool> confirmProfilePin(
  BuildContext context,
  WidgetRef ref,
  Profile profile, {
  String title = 'Code PIN actuel',
}) async {
  if (!profile.isLocked) return true;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.pal.surface,
    builder: (ctx) => _PinSheet(
      title: title,
      subtitle: profile.name,
      onPin: (pin) async {
        final guard = ref.read(pinGuardProvider);
        return switch (guard.check(profile, pin)) {
          PinCheck.ok => (true, null),
          PinCheck.wrong => (false, 'Code incorrect.'),
          PinCheck.lockedOut => (
            false,
            lockoutMessage(guard.remainingLock(profile.id) ?? Duration.zero),
          ),
        };
      },
    ),
  );
  return ok == true;
}

/// Saisie d'un nouveau PIN, deux fois. Renvoie le PIN, ou null si annulé.
Future<String?> chooseNewPin(BuildContext context) async {
  String? first;
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.pal.surface,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => _PinSheet(
        title: first == null ? 'Nouveau code PIN' : 'Confirme le code',
        subtitle: '4 chiffres, propres à ce profil',
        returnPin: true,
        onPin: (pin) async {
          if (first == null) {
            setState(() => first = pin);
            return (false, null);
          }
          if (pin == first) return (true, null);
          setState(() => first = null);
          return (false, 'Les deux codes ne correspondent pas.');
        },
      ),
    ),
  );
}

class _PinSheet extends StatefulWidget {
  const _PinSheet({
    required this.title,
    required this.subtitle,
    required this.onPin,
    this.returnPin = false,
  });

  final String title;
  final String subtitle;

  /// (succès, message d'erreur éventuel).
  final Future<(bool, String?)> Function(String pin) onPin;

  /// true : la feuille renvoie le PIN ; false : elle renvoie true.
  final bool returnPin;

  @override
  State<_PinSheet> createState() => _PinSheetState();
}

class _PinSheetState extends State<_PinSheet> {
  String? _error;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(widget.subtitle, style: TextStyle(color: p.muted)),
            const SizedBox(height: 20),
            PinPad(
              error: _error,
              onCompleted: (pin) async {
                final (ok, error) = await widget.onPin(pin);
                if (!mounted) return ok;
                if (ok) {
                  Navigator.of(context).pop(widget.returnPin ? pin : true);
                } else {
                  setState(() => _error = error);
                }
                return ok;
              },
            ),
          ],
        ),
      ),
    );
  }
}
