import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/app_settings_service.dart';
import '../../services/auth_service.dart';
import '../../utils/app_strings.dart';
import '../../utils/theme.dart';
import '../../widgets/app_drawer.dart';
import 'admin_notifications_screen.dart';
import 'admin_profile_screen.dart';
import 'all_reports_screen.dart';
import 'analytics_screen.dart';
import 'audit_log_screen.dart';
import 'manage_users_screen.dart';
import 'manage_zones_screen.dart';
import 'register_user_screen.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  // Filter states
  Map<String, bool> statusFilters = {
    'pending': true,
    'in-progress': true,
    'escalated': true,
    'resolved': true,
    'rejected': true,
  };

  Map<String, bool> priorityFilters = {
    'high': true,
    'medium': true,
    'low': true,
  };

  Map<String, bool> categoryFilters = {
    'infrastructure': true,
    'health': true,
    'education': true,
    'security': true,
    'environment': true,
    'other': true,
  };

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    final language = context.watch<AppSettingsService>().language;
    String t(String key, {Map<String, String>? params}) =>
        AppStrings.tr(language, key, params: params);

    if (user == null || !user.isAdmin) {
      return const Scaffold(
        body: Center(child: Text('Access Denied')),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      drawer: AppDrawer(user: user),
      appBar: AppBar(
        title: Text(t('adminDashboard')),
        leading: IconButton(
          icon: const Icon(Icons.home_rounded),
          tooltip: t('dashboard'),
          onPressed: () {
            Navigator.of(context).pushReplacementNamed('/admin');
          },
        ),
        actions: [
          // Filter button
          IconButton(
            icon: const Icon(Icons.filter_list_rounded),
            tooltip: t('filterReports'),
            onPressed: _showFilterDialog,
          ),
          // Notification button
          IconButton(
            icon: const Icon(Icons.notifications_rounded),
            tooltip: t('notifications'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminNotificationsScreen(admin: user),
                ),
              );
            },
          ),
          // Profile button
          IconButton(
            icon: const Icon(Icons.person_rounded),
            tooltip: t('profile'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminProfileScreen(admin: user),
                ),
              );
            },
          ),
          // Logout button
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'logout') {
                context.read<AuthService>().logout();
                Navigator.of(context).pushReplacementNamed('/');
              }
            },
            itemBuilder: (BuildContext context) => [
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Logout', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Stats (compact 4-column row) ──
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('reports')
                  .snapshots(),
              builder: (context, snapshot) {
                final docs = snapshot.data?.docs ?? [];
                final total = docs.length;
                final pending =
                    docs.where((d) => (d['status'] ?? '') == 'pending').length;
                final inProgress = docs
                    .where((d) => (d['status'] ?? '') == 'in-progress')
                    .length;
                final resolved =
                    docs.where((d) => (d['status'] ?? '') == 'resolved').length;

                return Row(
                  children: [
                    _StatCard(t('total'), total,
                        const Color(0xFF1B5E20), Icons.bar_chart_rounded),
                    const SizedBox(width: 8),
                    _StatCard(t('pending'), pending,
                        AppColors.warning, Icons.hourglass_top_rounded),
                    const SizedBox(width: 8),
                    _StatCard(t('active'), inProgress,
                        Colors.blue, Icons.sync_rounded),
                    const SizedBox(width: 8),
                    _StatCard(t('resolved'), resolved,
                        AppColors.success, Icons.task_alt_rounded),
                  ],
                );
              },
            ),
            const SizedBox(height: 28),

            // ── System Management ──
                Text(t('systemManagement'),
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 14),
            // ── Row 1: Register leader + All reports ──
            Row(
              children: [
                Expanded(
                  child: _ManageCard(
                    icon: Icons.person_add_alt_1_rounded,
                    label: t('registerCellLeader'),
                    subtitle: t('addNewLeader'),
                    color: Colors.indigo,
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(
                            builder: (_) => const RegisterUserScreen(
                              lockRole: true,
                              lockedRole: 'cell_leader',
                            ))),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ManageCard(
                    icon: Icons.description_rounded,
                    label: t('allReports'),
                    subtitle: t('viewAndMonitor'),
                    color: const Color(0xFFE65100),
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(
                            builder: (_) => const AllReportsScreen())),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // ── Row 2: Analytics + Audit Log ──
            Row(
              children: [
                Expanded(
                  child: _ManageCard(
                    icon: Icons.bar_chart_rounded,
                    label: 'Analytics',
                    subtitle: t('reportsAndInsights'),
                    color: const Color(0xFF1565C0),
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(
                            builder: (_) => const AnalyticsScreen())),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ManageCard(
                    icon: Icons.history_rounded,
                    label: 'Audit Log',
                    subtitle: t('whoDidWhat'),
                    color: const Color(0xFF4A148C),
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(
                            builder: (_) => const AuditLogScreen())),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // ── Row 3: Manage Zones + Manage Users ──
            Row(
              children: [
                Expanded(
                  child: _ManageCard(
                    icon: Icons.map_rounded,
                    label: t('manageZones'),
                    subtitle: t('provinceToVillage'),
                    color: const Color(0xFF1B5E20),
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(
                            builder: (_) => const ManageZonesScreen())),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ManageCard(
                    icon: Icons.people_rounded,
                    label: t('manageUsers'),
                    subtitle: t('allSystemUsers'),
                    color: const Color(0xFF00695C),
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(
                            builder: (_) => const ManageUsersScreen())),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),

            // ── Recent Activity ──
            const Text('Recent Activity',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 14),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('reports')
                  .orderBy('createdAt', descending: true)
                  .limit(10)
                  .snapshots(),
              builder: (context, snapshot) {
                final allDocs = snapshot.data?.docs ?? [];
                
                // Apply filters
                final filteredDocs = allDocs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final status = data['status'] ?? 'pending';
                  final category = data['category'] ?? 'other';
                  final priority = data['priority'] ?? 'low';
                  
                  // Check all filter conditions
                  final statusMatch = activeStatuses.contains(status);
                  final categoryMatch = activeCategories.contains(category);
                  final priorityMatch = activePriorities.contains(priority);
                  
                  return statusMatch && categoryMatch && priorityMatch;
                }).toList();
                
                if (filteredDocs.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(
                            Icons.filter_list_rounded,
                            size: 48,
                            color: AppColors.textSecondary.withValues(alpha: 0.3),
                          ),
                          const SizedBox(height: 12),
                          Text(t('noReportsMatchFilters'),
                              style: const TextStyle(color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                  );
                }
                return Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: filteredDocs.map((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      final status = data['status'] ?? 'pending';
                      final village =
                          (data['location'] as Map?)?['village'] ?? '';
                      return ListTile(
                        title: Text(data['citizenName'] ?? '',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w600)),
                        subtitle: Text(village,
                            style: const TextStyle(fontSize: 12)),
                        trailing: _statusBadgeFromString(status),
                        onTap: () {
                          // can tap to view detail
                        },
                      );
                    }).toList(),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _statusBadgeFromString(String status) {
    final colors = {
      'pending': AppColors.warning,
      'in-progress': Colors.blue,
      'escalated': AppColors.error,
      'resolved': AppColors.success,
      'rejected': Colors.grey,
    };
    final color = colors[status] ?? AppColors.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
            fontSize: 9, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }

  void _showFilterDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _FilterPanel(
        statusFilters: statusFilters,
        priorityFilters: priorityFilters,
        categoryFilters: categoryFilters,
        onStatusChange: (status, value) {
          setState(() => statusFilters[status] = value);
        },
        onPriorityChange: (priority, value) {
          setState(() => priorityFilters[priority] = value);
        },
        onCategoryChange: (category, value) {
          setState(() => categoryFilters[category] = value);
        },
        onReset: _resetFilters,
      ),
    );
  }

  void _resetFilters() {
    setState(() {
      statusFilters.updateAll((key, value) => true);
      priorityFilters.updateAll((key, value) => true);
      categoryFilters.updateAll((key, value) => true);
    });
    Navigator.pop(context);
  }

  List<String> get activeStatuses =>
      statusFilters.entries.where((e) => e.value).map((e) => e.key).toList();
  List<String> get activePriorities =>
      priorityFilters.entries.where((e) => e.value).map((e) => e.key).toList();
  List<String> get activeCategories =>
      categoryFilters.entries.where((e) => e.value).map((e) => e.key).toList();
}

class _StatCard extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;

  const _StatCard(this.label, this.count, this.color, this.icon);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 6),
            Text(count.toString(),
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: color)),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 10, color: AppColors.textSecondary),
                overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

class _ManageCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ManageCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.15)),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    color.withValues(alpha: 0.15),
                    color.withValues(alpha: 0.25),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 12),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    height: 1.3)),
            const SizedBox(height: 4),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 11,
                    color: color.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

class _FilterPanel extends StatelessWidget {
  final Map<String, bool> statusFilters;
  final Map<String, bool> priorityFilters;
  final Map<String, bool> categoryFilters;
  final Function(String, bool) onStatusChange;
  final Function(String, bool) onPriorityChange;
  final Function(String, bool) onCategoryChange;
  final VoidCallback onReset;

  const _FilterPanel({
    required this.statusFilters,
    required this.priorityFilters,
    required this.categoryFilters,
    required this.onStatusChange,
    required this.onPriorityChange,
    required this.onCategoryChange,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Filter Reports',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Report Status ──
          _FilterSection(
            title: 'Report Status',
            description: 'Filter by report status',
            children: [
              _FilterCheckbox(
                label: 'Pending',
                value: statusFilters['pending'] ?? true,
                onChanged: (val) => onStatusChange('pending', val ?? false),
              ),
              _FilterCheckbox(
                label: 'In Progress',
                value: statusFilters['in-progress'] ?? true,
                onChanged: (val) => onStatusChange('in-progress', val ?? false),
              ),
              _FilterCheckbox(
                label: 'Escalated',
                value: statusFilters['escalated'] ?? true,
                onChanged: (val) => onStatusChange('escalated', val ?? false),
              ),
              _FilterCheckbox(
                label: 'Resolved',
                value: statusFilters['resolved'] ?? true,
                onChanged: (val) => onStatusChange('resolved', val ?? false),
              ),
              _FilterCheckbox(
                label: 'Rejected',
                value: statusFilters['rejected'] ?? true,
                onChanged: (val) => onStatusChange('rejected', val ?? false),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Priority Level ──
          _FilterSection(
            title: 'Priority Level',
            description: 'Filter by importance',
            children: [
              _FilterCheckbox(
                label: 'High Priority',
                value: priorityFilters['high'] ?? true,
                onChanged: (val) => onPriorityChange('high', val ?? false),
              ),
              _FilterCheckbox(
                label: 'Medium Priority',
                value: priorityFilters['medium'] ?? true,
                onChanged: (val) => onPriorityChange('medium', val ?? false),
              ),
              _FilterCheckbox(
                label: 'Low Priority',
                value: priorityFilters['low'] ?? true,
                onChanged: (val) => onPriorityChange('low', val ?? false),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Category ──
          _FilterSection(
            title: 'Issue Category',
            description: 'Select categories to display',
            children: [
              _FilterCheckbox(
                label: 'Infrastructure',
                value: categoryFilters['infrastructure'] ?? true,
                onChanged: (val) =>
                    onCategoryChange('infrastructure', val ?? false),
              ),
              _FilterCheckbox(
                label: 'Health',
                value: categoryFilters['health'] ?? true,
                onChanged: (val) => onCategoryChange('health', val ?? false),
              ),
              _FilterCheckbox(
                label: 'Education',
                value: categoryFilters['education'] ?? true,
                onChanged: (val) => onCategoryChange('education', val ?? false),
              ),
              _FilterCheckbox(
                label: 'Security',
                value: categoryFilters['security'] ?? true,
                onChanged: (val) => onCategoryChange('security', val ?? false),
              ),
              _FilterCheckbox(
                label: 'Environment',
                value: categoryFilters['environment'] ?? true,
                onChanged: (val) =>
                    onCategoryChange('environment', val ?? false),
              ),
              _FilterCheckbox(
                label: 'Other',
                value: categoryFilters['other'] ?? true,
                onChanged: (val) => onCategoryChange('other', val ?? false),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // ── Action Buttons ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onReset,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Reset to default',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Apply Filters',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterSection extends StatelessWidget {
  final String title;
  final String description;
  final List<Widget> children;

  const _FilterSection({
    required this.title,
    required this.description,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          description,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    );
  }
}

class _FilterCheckbox extends StatelessWidget {
  final String label;
  final bool value;
  final Function(bool?) onChanged;

  const _FilterCheckbox({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      title: Text(
        label,
        style: const TextStyle(
          fontSize: 14,
          color: AppColors.textPrimary,
        ),
      ),
      value: value,
      onChanged: onChanged,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      activeColor: AppColors.primary,
    );
  }
}
