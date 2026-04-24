import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user_model.dart';
import '../screens/admin/register_user_screen.dart';
import '../screens/home/assign_task_screen.dart';
import '../screens/home/escalations_screen.dart';
import '../screens/home/my_tasks_screen.dart';
import '../screens/home/village_reports_screen.dart';
import '../screens/profile/about_screen.dart';
import '../screens/profile/help_support_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/profile/settings_screen.dart';
import '../services/auth_service.dart';
import '../utils/theme.dart';

class AppDrawer extends StatelessWidget {
  final UserModel? user;

  const AppDrawer({super.key, this.user});

  @override
  Widget build(BuildContext context) {
    final currentUser = user ?? context.watch<AuthService>().currentUser;

    if (currentUser == null) {
      return const SizedBox.shrink();
    }

    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // ── Header ──────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(16, 48, 16, 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF1B5E20), Color(0xFF2E7D32)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar circle
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      currentUser.initials,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  currentUser.fullName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    currentUser.displayRole.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                if (currentUser.village != null || currentUser.cell != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined,
                          size: 12, color: Colors.white60),
                      const SizedBox(width: 4),
                      Text(
                        currentUser.village ??
                            currentUser.cell ??
                            '',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 8),

          // ── Navigation Items (Role-based) ────────────────────────────────
          if (currentUser.isAdmin)
            _buildAdminMenu(context)
          else if (currentUser.isCellLeader)
            _buildCellLeaderMenu(context, currentUser)
          else if (currentUser.isVillageLeader)
            _buildVillageLeaderMenu(context, currentUser)
          else
            _buildCitizenMenu(context),

          const Divider(height: 24),

          // ── Common Section ───────────────────────────────────────────────
          const _DrawerSection(label: 'APP'),
          _DrawerItem(
            icon: Icons.settings_rounded,
            label: 'Settings',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
          _DrawerItem(
            icon: Icons.help_rounded,
            label: 'Help & Support',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const HelpSupportScreen()),
              );
            },
          ),
          _DrawerItem(
            icon: Icons.info_rounded,
            label: 'About',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AboutScreen()),
              );
            },
          ),

          const SizedBox(height: 16),

          // ── Logout ───────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon:
                  const Icon(Icons.logout_rounded, color: Colors.white, size: 18),
              label: const Text(
                'Sign Out',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              onPressed: () {
                context.read<AuthService>().logout();
                Navigator.of(context).pushReplacementNamed('/');
              },
            ),
          ),
        ],
      ),
    );
  }

  // ── Admin Menu ─────────────────────────────────────────────────────────────
  Widget _buildAdminMenu(BuildContext context) {
    return Column(
      children: [
        const _DrawerSection(label: 'SYSTEM'),
        _DrawerItem(
          icon: Icons.dashboard_rounded,
          label: 'Dashboard',
          onTap: () {
            Navigator.pop(context);
            Navigator.pushNamedAndRemoveUntil(
                context, '/admin', (r) => false);
          },
        ),
        _DrawerItem(
          icon: Icons.description_rounded,
          label: 'All Reports',
          onTap: () {
            Navigator.pop(context);
            Navigator.pushNamed(context, '/admin');
          },
        ),
        _DrawerItem(
          icon: Icons.bar_chart_rounded,
          label: 'Analytics',
          onTap: () {
            Navigator.pop(context);
            Navigator.pushNamed(context, '/admin');
          },
        ),
        const SizedBox(height: 8),
        const _DrawerSection(label: 'MANAGEMENT'),
        _DrawerItem(
          icon: Icons.people_rounded,
          label: 'Manage Users',
          onTap: () {
            Navigator.pop(context);
            Navigator.pushNamed(context, '/admin');
          },
        ),
        _DrawerItem(
          icon: Icons.map_rounded,
          label: 'Manage Zones',
          onTap: () {
            Navigator.pop(context);
            Navigator.pushNamed(context, '/admin');
          },
        ),
        _DrawerItem(
          icon: Icons.history_rounded,
          label: 'Audit Log',
          onTap: () {
            Navigator.pop(context);
            Navigator.pushNamed(context, '/admin');
          },
        ),
        const SizedBox(height: 8),
        const _DrawerSection(label: 'ACCOUNT'),
        _DrawerItem(
          icon: Icons.person_rounded,
          label: 'My Profile',
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            );
          },
        ),
      ],
    );
  }

  // ── Cell Leader Menu ───────────────────────────────────────────────────────
  Widget _buildCellLeaderMenu(BuildContext context, UserModel user) {
    return Column(
      children: [
        const _DrawerSection(label: 'DASHBOARD'),
        _DrawerItem(
          icon: Icons.dashboard_rounded,
          label: 'Dashboard',
          onTap: () {
            Navigator.pop(context);
            Navigator.pushNamedAndRemoveUntil(
                context, '/home', (r) => false);
          },
        ),
        const SizedBox(height: 8),
        const _DrawerSection(label: 'REPORTS & TASKS'),
        _DrawerItem(
          icon: Icons.description_rounded,
          label: 'Area Reports',
          onTap: () {
            Navigator.pop(context);
            Navigator.pushNamedAndRemoveUntil(
                context, '/home', (r) => false);
          },
        ),
        _DrawerItem(
          icon: Icons.assignment_ind_rounded,
          label: 'Assign Task',
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AssignTaskScreen()),
            );
          },
        ),
        _DrawerItem(
          icon: Icons.checklist_rounded,
          label: 'My Tasks',
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MyTasksScreen()),
            );
          },
        ),
        _DrawerItem(
          icon: Icons.arrow_upward_rounded,
          label: 'Escalations',
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const EscalationsScreen()),
            );
          },
        ),
        const SizedBox(height: 8),
        const _DrawerSection(label: 'REGISTER'),
        _DrawerItem(
          icon: Icons.person_add_rounded,
          label: 'Register Village Leader',
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => RegisterUserScreen(
                  lockRole: true,
                  lockedRole: 'village_leader',
                  prefillDistrict: user.district,
                  prefillSector: user.sector,
                  prefillCell: user.cell,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        const _DrawerSection(label: 'ACCOUNT'),
        _DrawerItem(
          icon: Icons.person_rounded,
          label: 'My Profile',
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            );
          },
        ),
      ],
    );
  }

  // ── Village Leader Menu ────────────────────────────────────────────────────
  Widget _buildVillageLeaderMenu(BuildContext context, UserModel user) {
    return Column(
      children: [
        const _DrawerSection(label: 'DASHBOARD'),
        _DrawerItem(
          icon: Icons.dashboard_rounded,
          label: 'Dashboard',
          onTap: () {
            Navigator.pop(context);
            Navigator.pushNamedAndRemoveUntil(
                context, '/home', (r) => false);
          },
        ),
        const SizedBox(height: 8),
        const _DrawerSection(label: 'REPORTS & TASKS'),
        _DrawerItem(
          icon: Icons.description_rounded,
          label: 'Village Reports',
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const VillageReportsScreen()),
            );
          },
        ),
        _DrawerItem(
          icon: Icons.checklist_rounded,
          label: 'My Tasks',
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MyTasksScreen()),
            );
          },
        ),
        _DrawerItem(
          icon: Icons.arrow_upward_rounded,
          label: 'Escalations',
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const EscalationsScreen()),
            );
          },
        ),
        const SizedBox(height: 8),
        const _DrawerSection(label: 'CITIZENS'),
        _DrawerItem(
          icon: Icons.person_add_rounded,
          label: 'Register Citizen',
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => RegisterUserScreen(
                  lockRole: true,
                  lockedRole: 'citizen',
                  prefillDistrict: user.district,
                  prefillSector: user.sector,
                  prefillCell: user.cell,
                  prefillVillage: user.village,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        const _DrawerSection(label: 'ACCOUNT'),
        _DrawerItem(
          icon: Icons.person_rounded,
          label: 'My Profile',
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            );
          },
        ),
      ],
    );
  }

  // ── Citizen Menu ───────────────────────────────────────────────────────────
  Widget _buildCitizenMenu(BuildContext context) {
    return Column(
      children: [
        const _DrawerSection(label: 'ACTIONS'),
        _DrawerItem(
          icon: Icons.home_rounded,
          label: 'Home',
          onTap: () {
            Navigator.pop(context);
            Navigator.pushNamedAndRemoveUntil(
                context, '/home', (r) => false);
          },
        ),
        _DrawerItem(
          icon: Icons.add_circle_rounded,
          label: 'Submit Report',
          onTap: () {
            Navigator.pop(context);
            Navigator.pushNamed(context, '/create-report');
          },
        ),
        _DrawerItem(
          icon: Icons.list_alt_rounded,
          label: 'My Reports',
          onTap: () {
            Navigator.pop(context);
            Navigator.pushNamed(context, '/my-reports');
          },
        ),
        const SizedBox(height: 8),
        const _DrawerSection(label: 'ACCOUNT'),
        _DrawerItem(
          icon: Icons.person_rounded,
          label: 'My Profile',
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            );
          },
        ),
      ],
    );
  }
}

// ── Section Header ───────────────────────────────────────────────────────────
class _DrawerSection extends StatelessWidget {
  final String label;

  const _DrawerSection({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

// ── Drawer Item ──────────────────────────────────────────────────────────────
class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        icon,
        color: AppColors.textSecondary,
        size: 20,
      ),
      title: Text(
        label,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
        ),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      onTap: onTap,
    );
  }
}
