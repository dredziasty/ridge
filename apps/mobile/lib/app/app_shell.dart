import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/ui/ui.dart';

class _ShellDestination {
  const _ShellDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const List<_ShellDestination> _destinations = [
  _ShellDestination(
    label: 'Mapa',
    icon: Icons.map_outlined,
    selectedIcon: Icons.map_rounded,
  ),
  _ShellDestination(
    label: 'Trasy',
    icon: Icons.route_outlined,
    selectedIcon: Icons.route_rounded,
  ),
  _ShellDestination(
    label: 'Statystyki',
    icon: Icons.bar_chart_outlined,
    selectedIcon: Icons.bar_chart_rounded,
  ),
  _ShellDestination(
    label: 'Profil',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
  ),
];

/// Adaptive 4-destination Material 3 shell: NavigationBar on phones (<600 dp),
/// NavigationRail on tablets and foldables (>=600 dp).
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onSelect(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final tokens = context.ridgeTokens;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: RidgeTheme.systemOverlayStyle(brightness),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final useRail = constraints.maxWidth >= 600;
          if (useRail) {
            return Scaffold(
              body: Row(
                children: [
                  SafeArea(
                    right: false,
                    child: NavigationRail(
                      selectedIndex: navigationShell.currentIndex,
                      onDestinationSelected: _onSelect,
                      leading: const Padding(
                        padding: EdgeInsets.only(top: 12, bottom: 16),
                        child: RidgeLogo(
                          variant: RidgeLogoVariant.mark,
                          size: 26,
                        ),
                      ),
                      destinations: [
                        for (final dest in _destinations)
                          NavigationRailDestination(
                            icon: Icon(dest.icon),
                            selectedIcon: Icon(dest.selectedIcon),
                            label: Text(dest.label),
                          ),
                      ],
                    ),
                  ),
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: tokens.lineSubtle,
                  ),
                  Expanded(child: navigationShell),
                ],
              ),
            );
          }

          return Scaffold(
            body: navigationShell,
            bottomNavigationBar: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: tokens.lineSubtle)),
              ),
              child: NavigationBar(
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: _onSelect,
                destinations: [
                  for (final dest in _destinations)
                    NavigationDestination(
                      icon: Icon(dest.icon),
                      selectedIcon: Icon(dest.selectedIcon),
                      label: dest.label,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
