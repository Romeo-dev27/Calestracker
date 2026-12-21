import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import 'equipment_picker.dart';
import 'equipment_providers.dart';
import 'equipment_screen.dart';

/// Today : bascule Maison / Parc en un tap (les exercices affichés ce jour-là
/// s'adaptent immédiatement) + accès rapide à « Mon matériel ».
class GearSwitchCard extends ConsumerWidget {
  const GearSwitchCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final cfg = ref.watch(equipmentProvider);
    return AppCard(
      key: const Key('gear-switch-card'),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Icon(LucideIcons.dumbbell, size: 18, color: p.muted),
          const SizedBox(width: 10),
          Expanded(
            child: KeyedSubtree(
              key: const Key('today-setup-switch'),
              child: SetupSwitch(
                active: cfg.active,
                onChanged: ref.read(equipmentProvider.notifier).setActive,
              ),
            ),
          ),
          IconButton(
            key: const Key('open-equipment'),
            tooltip: 'Mon matériel',
            onPressed: () => openEquipment(context),
            icon: Icon(LucideIcons.settings2, size: 18, color: p.muted),
          ),
        ],
      ),
    );
  }
}
