import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Compact Gold-Dark bottom navigation bar for Career Hub sections.
class CareerNavigation extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;

  const CareerNavigation({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      height: 58,
      backgroundColor: AppTheme.surface,
      indicatorColor: AppTheme.gold.withAlpha(45),
      selectedIndex: currentIndex,
      onDestinationSelected: onSelect,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.newspaper_outlined, size: 20),
          selectedIcon: Icon(Icons.newspaper_rounded, size: 20, color: AppTheme.goldBright),
          label: 'Merkez',
        ),
        NavigationDestination(
          icon: Icon(Icons.style_outlined, size: 20),
          selectedIcon: Icon(Icons.style_rounded, size: 20, color: AppTheme.goldBright),
          label: 'Kadro & Kart',
        ),
        NavigationDestination(
          icon: Icon(Icons.swap_horiz_rounded, size: 20),
          selectedIcon: Icon(Icons.swap_horiz_rounded, size: 20, color: AppTheme.goldBright),
          label: 'Transfer',
        ),
        NavigationDestination(
          icon: Icon(Icons.emoji_events_outlined, size: 20),
          selectedIcon: Icon(Icons.emoji_events_rounded, size: 20, color: AppTheme.goldBright),
          label: 'Lig & Fikstür',
        ),
      ],
    );
  }
}
