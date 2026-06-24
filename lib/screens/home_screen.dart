import 'package:flutter/material.dart';
import 'navigation.dart';
import 'dashboard_screen.dart';
import 'members/members_screen.dart';
import 'health/health_screen.dart';
import 'diary/diary_screen.dart';
import 'vault/vault_lock_screen.dart';
import 'settings/settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  HealthNavigation? _healthNav;
  final _healthKey = GlobalKey<HealthScreenState>();

  void _navigateTo(int index, {HealthNavigation? health}) {
    setState(() {
      _currentIndex = index;
      _healthNav = health;
    });
    if (index == 2 && health != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _healthKey.currentState?.applyNavigation(health);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: [
        DashboardScreen(onNavigate: _navigateTo),
        const MembersScreen(),
        HealthScreen(key: _healthKey, initialNavigation: _healthNav),
        const DiaryScreen(),
        const VaultLockScreen(),
        const SettingsScreen(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: '首页'),
          NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: '成员'),
          NavigationDestination(icon: Icon(Icons.favorite_outline), selectedIcon: Icon(Icons.favorite), label: '健康'),
          NavigationDestination(icon: Icon(Icons.book_outlined), selectedIcon: Icon(Icons.book), label: '日记'),
          NavigationDestination(icon: Icon(Icons.shield_outlined), selectedIcon: Icon(Icons.shield), label: '密码箱'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: '设置'),
        ],
      ),
    );
  }
}
