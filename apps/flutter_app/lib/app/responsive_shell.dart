import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ResponsiveShell extends StatelessWidget {
  const ResponsiveShell({
    required this.navigationShell,
    super.key,
  });

  final StatefulNavigationShell navigationShell;

  static const _destinations = [
    (label: 'Today', icon: Icons.today_outlined, selected: Icons.today),
    (label: 'Games', icon: Icons.grid_view_outlined, selected: Icons.grid_view_rounded),
    (label: 'Standings', icon: Icons.leaderboard_outlined, selected: Icons.leaderboard),
    (label: 'Profile', icon: Icons.person_outline, selected: Icons.person),
  ];

  void _onTap(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 840;

        if (isWide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: navigationShell.currentIndex,
                  onDestinationSelected: _onTap,
                  labelType: NavigationRailLabelType.all,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: DmSpacing.lg),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: DmColors.accentMuted,
                        borderRadius: BorderRadius.circular(DmRadius.md),
                        border: Border.all(
                          color: DmColors.accent.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Icon(
                        Icons.blur_circular_rounded,
                        size: 20,
                        color: DmColors.accentBright,
                      ),
                    ),
                  ),
                  destinations: [
                    for (final d in _destinations)
                      NavigationRailDestination(
                        icon: Icon(d.icon),
                        selectedIcon: Icon(d.selected),
                        label: Text(d.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1, color: DmColors.border),
                Expanded(child: navigationShell),
              ],
            ),
          );
        }

        return Scaffold(
          body: navigationShell,
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: DmColors.border)),
            ),
            child: NavigationBar(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _onTap,
              destinations: [
                for (final d in _destinations)
                  NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selected),
                    label: d.label,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
