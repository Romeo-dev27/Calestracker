import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Coque de l'app : contenu + barre de navigation basse (accessible au pouce).
/// Sur grand écran, le contenu est centré avec une largeur maximale.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const _destinations = <NavigationDestination>[
    NavigationDestination(
      icon: Icon(LucideIcons.layoutDashboard),
      label: 'Today',
    ),
    NavigationDestination(icon: Icon(LucideIcons.timer), label: 'Timer'),
    NavigationDestination(icon: Icon(LucideIcons.network), label: 'Skills'),
    NavigationDestination(icon: Icon(LucideIcons.flame), label: 'Stats'),
    NavigationDestination(icon: Icon(LucideIcons.menu), label: 'Plus'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: shell,
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        destinations: _destinations,
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
      ),
    );
  }
}
