import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/updates/state/update_controller.dart';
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
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const int _profileDestinationIndex = 3;

  void _onSelect(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  Widget _destinationIcon(
    IconData icon, {
    required bool showBadge,
    required RidgeTokens tokens,
  }) {
    if (!showBadge) return Icon(icon);
    return Badge(
      backgroundColor: tokens.accent,
      smallSize: 8,
      child: Icon(icon),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final tokens = context.ridgeTokens;
    final hasUpdate = ref.watch(
      updateControllerProvider.select((state) => state.hasAvailableUpdate),
    );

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
                        for (var i = 0; i < _destinations.length; i++)
                          NavigationRailDestination(
                            icon: _destinationIcon(
                              _destinations[i].icon,
                              showBadge:
                                  hasUpdate && i == _profileDestinationIndex,
                              tokens: tokens,
                            ),
                            selectedIcon: _destinationIcon(
                              _destinations[i].selectedIcon,
                              showBadge:
                                  hasUpdate && i == _profileDestinationIndex,
                              tokens: tokens,
                            ),
                            label: Text(_destinations[i].label),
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
                  for (var i = 0; i < _destinations.length; i++)
                    NavigationDestination(
                      icon: _destinationIcon(
                        _destinations[i].icon,
                        showBadge: hasUpdate && i == _profileDestinationIndex,
                        tokens: tokens,
                      ),
                      selectedIcon: _destinationIcon(
                        _destinations[i].selectedIcon,
                        showBadge: hasUpdate && i == _profileDestinationIndex,
                        tokens: tokens,
                      ),
                      label: _destinations[i].label,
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
