import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_settings_service.dart';
import '../services/auth_service.dart';
import '../utils/app_strings.dart';
import 'admin/admin_dashboard.dart';
import 'admin/all_reports_screen.dart';
import 'home/citizen_home.dart';
import 'home/leader_home.dart';
import 'home/village_reports_screen.dart';
import 'map_screen.dart';
import 'navigation_state.dart';
import 'profile/profile_screen.dart';
import 'report/create_report_screen.dart';
import 'report/my_reports_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = homeTabIndex.value;
    homeTabIndex.addListener(_syncTabIndex);
  }

  @override
  void dispose() {
    homeTabIndex.removeListener(_syncTabIndex);
    super.dispose();
  }

  void _syncTabIndex() {
    if (!mounted) return;
    if (_currentIndex != homeTabIndex.value) {
      setState(() => _currentIndex = homeTabIndex.value);
    }
  }

  void _openCenterAction(BuildContext context, dynamic user) {
    if (user.isAdmin || user.role == 'admin') {
      homeTabIndex.value = 2;
      return;
    }
    if (user.isLeader) {
      homeTabIndex.value = 2;
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreateReportScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authService = context.watch<AuthService>();
    final user = authService.currentUser;

    // Show loading while user profile is being fetched
    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    debugPrint('🏠 HomeScreen - User role: ${user.role}, isAdmin: ${user.isAdmin}');

    final homeScreen = (user.isAdmin || user.role == 'admin')
        ? const AdminDashboard()
        : user.isLeader
            ? const LeaderHome()
            : const CitizenHome();

    final myReportsScreen = (user.isAdmin || user.role == 'admin')
        ? const AllReportsScreen()
        : user.isLeader
            ? const VillageReportsScreen()
            : const MyReportsScreen();

    final screens = [
      homeScreen,
      const MapScreen(),
      myReportsScreen,
      const ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFF20F6FF), Color(0xFF0DD6E2)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF20F6FF).withValues(alpha: 0.45),
              blurRadius: 18,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            mouseCursor: SystemMouseCursors.click,
            customBorder: const CircleBorder(),
            onTap: () => _openCenterAction(context, user),
            child: const Icon(Icons.add, color: Colors.white, size: 34),
          ),
        ),
      ),
      bottomNavigationBar: _GlobalBottomNav(
        currentIndex: _currentIndex,
        onChanged: (index) {
          homeTabIndex.value = index;
          setState(() => _currentIndex = index);
        },
      ),
    );
  }
}

class _GlobalBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;

  const _GlobalBottomNav({
    required this.currentIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final language = context.watch<AppSettingsService>().language;
    String t(String key) => AppStrings.tr(language, key);

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF101A3A),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _NavItem(
              label: t('home'),
              icon: Icons.home_rounded,
              selected: currentIndex == 0,
              onTap: () => onChanged(0),
            ),
            _NavItem(
              label: t('map'),
              icon: Icons.map_rounded,
              selected: currentIndex == 1,
              onTap: () => onChanged(1),
            ),
            const SizedBox(width: 64),
            _NavItem(
              label: t('myReports'),
              icon: Icons.assignment_rounded,
              selected: currentIndex == 2,
              onTap: () => onChanged(2),
            ),
            _NavItem(
              label: t('profile'),
              icon: Icons.person_rounded,
              selected: currentIndex == 3,
              onTap: () => onChanged(3),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? const Color(0xFF20F6FF) : const Color(0xFFB3BFE5);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF1B2A57) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

