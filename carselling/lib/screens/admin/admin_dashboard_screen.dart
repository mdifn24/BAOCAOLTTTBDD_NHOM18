import 'package:flutter/material.dart';
import 'showroom_list_screen.dart';
import 'user_management_screen.dart';
import '../admin_car_list_screen.dart';
import 'make_list_screen.dart';
import 'support_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  final int initialTab;
  
  const AdminDashboardScreen({
    super.key,
    this.initialTab = 0,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản lý Admin'),
      ),
      body: Row(
        children: [
          // Navigation rail on the left
          NavigationRail(
            selectedIndex: _currentIndex,
            onDestinationSelected: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
            labelType: NavigationRailLabelType.selected,
            destinations: const [
              NavigationRailDestination(
                icon: Icon(Icons.directions_car),
                label: Text('Xe'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.business),
                label: Text('Hãng xe'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.store),
                label: Text('Showroom'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.people),
                label: Text('Users'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.support_agent),
                label: Text('Support'),
              ),
            ],
          ),
          // Vertical divider
          const VerticalDivider(thickness: 1, width: 1),
          // Main content area
          Expanded(
            child: IndexedStack(
              index: _currentIndex,
              children: const [
                AdminCarListScreen(),
                MakeListScreen(),
                ShowroomListScreen(),
                UserManagementScreen(),
                AdminSupportScreen(),
              ],
            ),
          ),
        ],
      ),
    );
  }

    // No longer needed as we're using direct screens in IndexedStack
}