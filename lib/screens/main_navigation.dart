import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import '../widgets/responsive_scaffold.dart';
import 'home_screen.dart';
import 'recovery_center_screen.dart';
import 'analytics_screen.dart';
import 'login_screen.dart';

class MainNavigation extends StatefulWidget {
  final int initialIndex;
  const MainNavigation({super.key, this.initialIndex = 0});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  late int _currentIndex;

  final List<Widget> _screens = const [
    HomeScreen(),
    RecoveryCenterScreen(),
    AnalyticsScreen(),
  ];

  final List<String> _titles = const [
    'Oralytics Dashboard',
    'Recovery Center',
    'Analytics & Health Trends',
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    if (_currentIndex >= _screens.length) {
      _currentIndex = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final userProvider = context.watch<UserProvider>();

    // AUTH GUARD: Mandatory Sign In Enforced
    if (!userProvider.isLoggedIn) {
      return const LoginScreen();
    }

    return ResponsiveScaffold(
      selectedIndex: _currentIndex,
      title: _titles[_currentIndex],
      onDestinationSelected: (index) {
        setState(() {
          _currentIndex = index;
        });
      },
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
    );
  }
}
