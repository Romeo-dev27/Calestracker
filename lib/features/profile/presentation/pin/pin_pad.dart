import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_theme.dart';

/// Pavé numérique de saisie d'un PIN à 4 chiffres (sans clavier système).
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.onCompleted,
    this.error,
    this.enabled = true,
  });

  /// Appelé avec les 4 chiffres ; renvoie true pour garder la saisie
  /// (succès), false pour l'effacer (erreur).
  final Future<bool> Function(String pin) onCompleted;
  final String? error;
  final bool enabled;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';
  bool _busy = false;

  Future<void> _tap(String d) async {
    if (_busy || !widget.enabled || _pin.length >= 4) return;
    HapticFeedback.selectionClick();
    setState(() => _pin += d);
    if (_pin.length == 4) {
      _busy = true;
      // Laisse le 4e point s'afficher avant le calcul de l'empreinte.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final keep = await widget.onCompleted(_pin);
      _busy = false;
      if (!keep && mounted) setState(() => _pin = '');
    }
  }

  void _back() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget key(String d) => _Key(
      key: Key('pin-key-$d'),
      onTap: () => _tap(d),
      child: Text(d, style: displayStyle(30, color: p.text)),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: '${_pin.length} chiffres saisis sur 4',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 4; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _pin.length ? p.accent : Colors.transparent,
                    border: Border.all(
                      color: i < _pin.length ? p.accent : p.border,
                      width: 2,
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 36,
          child: Center(
            child: widget.error == null
                ? null
                : Text(
                    widget.error!,
                    key: const Key('pin-error'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.danger, fontSize: 13),
                  ),
          ),
        ),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [for (final d in row) key(d)],
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 84, height: 72),
            key('0'),
            _Key(
              key: const Key('pin-back'),
              onTap: _back,
              semantic: 'Effacer',
              child: Icon(LucideIcons.delete, color: p.muted),
            ),
          ],
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    super.key,
    required this.child,
    required this.onTap,
    this.semantic,
  });

  final Widget child;
  final VoidCallback onTap;
  final String? semantic;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Semantics(
        button: true,
        label: semantic,
        child: Material(
          color: context.pal.surfaceHigh,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 72, height: 60, child: Center(child: child)),
          ),
        ),
      ),
    );
  }
}
