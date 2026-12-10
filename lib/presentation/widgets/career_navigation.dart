import 'package:flutter/material.dart';

/// Bottom navigation bar for Career Hub sections (Stage 5 foundation).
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
      selectedIndex: currentIndex,
      onDestinationSelected: onSelect,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.emoji_events_outlined),
          selectedIcon: Icon(Icons.emoji_events),
          label: 'Lig',
        ),
        NavigationDestination(
          icon: Icon(Icons.calendar_month_outlined),
          selectedIcon: Icon(Icons.calendar_month),
          label: 'Fikstür',
        ),
        NavigationDestination(
          icon: Icon(Icons.groups_outlined),
          selectedIcon: Icon(Icons.groups),
          label: 'Kadro',
        ),
      ],
    );
  }
}
