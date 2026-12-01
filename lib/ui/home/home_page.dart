import 'package:flutter/material.dart';

import '../bookings/bookings_page.dart';
import '../profile/profile_page.dart';
import '../services/nearby_page.dart';
import '../services/service_list_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  static const _destinations = [
    NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Services'),
    NavigationDestination(icon: Icon(Icons.map_outlined), label: 'Nearby'),
    NavigationDestination(
        icon: Icon(Icons.event_note_outlined), label: 'Bookings'),
    NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
  ];

  static const _railDestinations = [
    NavigationRailDestination(
        icon: Icon(Icons.home_outlined), label: Text('Services')),
    NavigationRailDestination(
        icon: Icon(Icons.map_outlined), label: Text('Nearby')),
    NavigationRailDestination(
      icon: Icon(Icons.event_note_outlined),
      label: Text('Bookings'),
    ),
    NavigationRailDestination(
        icon: Icon(Icons.person_outline), label: Text('Profile')),
  ];

  Widget get _current {
    return switch (_index) {
      0 => const ServiceListPage(),
      1 => const NearbyPage(),
      2 => const BookingsPage(),
      _ => const ProfilePage(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 720;
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: (value) => setState(() => _index = value),
              labelType: NavigationRailLabelType.all,
              destinations: _railDestinations,
            ),
            const VerticalDivider(width: 1),
            Expanded(child: _current),
          ],
        ),
      );
    }
    return Scaffold(
      body: _current,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: _destinations,
      ),
    );
  }
}
