import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../domain/equipment.dart';

IconData gearIcon(Gear g) => switch (g) {
  Gear.pullupBar => LucideIcons.gripHorizontal,
  Gear.dipBars => LucideIcons.alignJustify,
  Gear.rings => LucideIcons.circleDot,
  Gear.floorOnly => LucideIcons.layoutGrid,
  Gear.bands => LucideIcons.cable,
  Gear.weights => LucideIcons.dumbbell,
  Gear.weightedVest => LucideIcons.shirt,
  Gear.parallettes => LucideIcons.rows2,
  Gear.twoChairs => LucideIcons.armchair,
  Gear.sturdyTable => LucideIcons.table,
  Gear.clearWall => LucideIcons.brickWall,
};

/// Sélecteur de matériel réutilisable (onboarding et Plus › Mon matériel) :
/// grille de cartes cliquables par groupe, cochables en un tap, avec le niveau
/// de résistance des élastiques.
class EquipmentPicker extends StatelessWidget {
  const EquipmentPicker({
    super.key,
    required this.setup,
    required this.onToggle,
    required this.onBandLevel,
  });

  final GearSetup setup;
  final ValueChanged<Gear> onToggle;
  final ValueChanged<BandLevel> onBandLevel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final group in GearGroup.values) ...[
          SectionLabel(group.label),
          _Grid(
            children: [
              for (final g in Gear.values.where((g) => g.group == group))
                _GearTile(
                  gear: g,
                  selected: setup.has(g),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onToggle(g);
                  },
                ),
            ],
          ),
          if (group == GearGroup.accessory && setup.has(Gear.bands)) ...[
            const SizedBox(height: 10),
            _BandLevels(level: setup.bandLevel, onChanged: onBandLevel),
          ],
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}

/// Grille responsive : 2 colonnes sur mobile, 3 dès que la place le permet.
class _Grid extends StatelessWidget {
  const _Grid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 8.0;
        final cols = c.maxWidth >= 460 ? 3 : 2;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: w, child: child),
          ],
        );
      },
    );
  }
}

class _GearTile extends StatelessWidget {
  const _GearTile({
    required this.gear,
    required this.selected,
    required this.onTap,
  });

  final Gear gear;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      button: true,
      selected: selected,
      label: gear.label,
      child: PressScale(
        onTap: onTap,
        child: AnimatedContainer(
          key: Key('gear-${gear.id}'),
          duration: const Duration(milliseconds: 200),
          constraints: const BoxConstraints(minHeight: 84),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? p.accentSoft : p.surfaceHigh,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? p.accent.withValues(alpha: 0.6) : p.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    gearIcon(gear),
                    size: 24,
                    color: selected ? p.accentText : p.muted,
                  ),
                  const Spacer(),
                  Icon(
                    selected ? LucideIcons.circleCheck : LucideIcons.circle,
                    size: 18,
                    color: selected ? p.accentText : p.muted,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                gear.label,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  height: 1.2,
                  color: selected ? p.text : p.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BandLevels extends StatelessWidget {
  const _BandLevels({required this.level, required this.onChanged});
  final BandLevel level;
  final ValueChanged<BandLevel> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Résistance de tes élastiques',
          style: TextStyle(color: context.pal.muted, fontSize: 12),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<BandLevel>(
            key: const Key('band-level'),
            showSelectedIcon: false,
            segments: [
              for (final b in BandLevel.values)
                ButtonSegment(value: b, label: Text(b.label)),
            ],
            selected: {level},
            onSelectionChanged: (v) => onChanged(v.first),
          ),
        ),
      ],
    );
  }
}

/// Bascule Maison / Parc (réutilisée dans Today, l'onboarding et l'écran).
class SetupSwitch extends StatelessWidget {
  const SetupSwitch({super.key, required this.active, required this.onChanged});

  final String active;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<String>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
          value: SetupId.home,
          icon: Icon(LucideIcons.house, size: 16),
          label: Text('Maison'),
        ),
        ButtonSegment(
          value: SetupId.park,
          icon: Icon(LucideIcons.trees, size: 16),
          label: Text('Parc'),
        ),
      ],
      selected: {active},
      onSelectionChanged: (v) {
        HapticFeedback.selectionClick();
        onChanged(v.first);
      },
    );
  }
}
