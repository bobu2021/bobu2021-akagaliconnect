
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/report_model.dart';
import '../../services/auth_service.dart';
import '../../services/report_service.dart';
import '../../utils/theme.dart';
import '../report/report_detail_screen.dart';

class VillageReportsScreen extends StatefulWidget {
  const VillageReportsScreen({super.key});

  @override
  State<VillageReportsScreen> createState() => _VillageReportsScreenState();
}

class _VillageReportsScreenState extends State<VillageReportsScreen> {
  String _filter = 'all';
  String _leaderSearch = '';
  final TextEditingController _leaderSearchController = TextEditingController();

  final _filters = [
    {'key': 'all', 'label': 'All'},
    {'key': 'pending', 'label': 'Pending'},
    {'key': 'in-progress', 'label': 'In Progress'},
    {'key': 'escalated', 'label': 'Escalated'},
    {'key': 'resolved', 'label': 'Resolved'},
  ];

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _leaderSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    final reportService = context.read<ReportService>();

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Village Reports'),
            if (user.role != 'cell_leader' && user.village != null)
              Text(
                user.village!,
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
          ],
        ),
      ),
      body: StreamBuilder<List<ReportModel>>(
        stream: reportService.getLeaderReports(
          role: user.role,
          village: user.village ?? '',
          cell: user.cell ?? '',
          sector: user.sector ?? '',
          district: user.district ?? '',
        ),
        builder: (context, snapshot) {
          final allReports = snapshot.data ?? [];

          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: user.role == 'cell_leader'
                ? FirebaseFirestore.instance
                    .collection('users')
                    .where('role', isEqualTo: 'village_leader')
                    .where('cell', isEqualTo: user.cell ?? '')
                    .snapshots()
                : const Stream.empty(),
            builder: (context, leadersSnapshot) {
              final leaderDocs = leadersSnapshot.data?.docs ?? [];

              final pending = allReports.where((r) => r.status == 'pending').length;
              final inProgress = allReports.where((r) => r.status == 'in-progress').length;
              final resolved = allReports.where((r) => r.status == 'resolved').length;
              final escalated = allReports.where((r) => r.status == 'escalated').length;

              final visibleLeaderDocs = leaderDocs.where((doc) {
                if (user.role != 'cell_leader') return true;
                final data = doc.data();
                final village = (data['village'] as String?)?.trim() ?? '';
                return _leaderSearch.trim().isEmpty ||
                    village.toLowerCase().contains(_leaderSearch.trim().toLowerCase());
              }).toList();

              final leaderGroups = visibleLeaderDocs.map((doc) {
                final data = doc.data();
                final leaderName = (data['fullName'] as String?)?.trim() ?? '';
                final village = (data['village'] as String?)?.trim() ?? '';

                final leaderReports = allReports.where((report) {
                  final reportVillage = (report.location['village'] as String?)?.trim() ?? '';
                  final assignedToLeader = report.assignedTo == doc.id;
                  final sameVillage = village.isNotEmpty && reportVillage.toLowerCase() == village.toLowerCase();
                  final statusMatches = _filter == 'all' || report.status == _filter;
                  return statusMatches && (assignedToLeader || sameVillage);
                }).toList();

                return _LeaderReportGroup(
                  leaderId: doc.id,
                  leaderName: leaderName.isEmpty ? 'Village Leader' : leaderName,
                  village: village.isEmpty ? 'Unknown village' : village,
                  reports: leaderReports,
                );
              }).toList();

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Track Villages Reports',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (user.role == 'cell_leader')
                          SizedBox(
                            width: 320,
                            child: TextField(
                              controller: _leaderSearchController,
                              onChanged: (value) => setState(() => _leaderSearch = value.trim()),
                              style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
                              decoration: InputDecoration(
                                hintText: 'Search village name',
                                hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                                prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary, size: 18),
                                filled: true,
                                fillColor: Colors.white,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: AppColors.border),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: AppColors.border),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: AppColors.primary, width: 1.2),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Container(
                    color: AppColors.primary,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
                    child: Row(
                      children: [
                        _StatBox(label: 'Total', count: allReports.length, color: Colors.white),
                        const SizedBox(width: 6),
                        _StatBox(label: 'Pending', count: pending, color: const Color(0xFFF57F17)),
                        const SizedBox(width: 6),
                        _StatBox(label: 'Active', count: inProgress, color: const Color(0xFF90CAF9)),
                        const SizedBox(width: 6),
                        _StatBox(label: 'Resolved', count: resolved, color: const Color(0xFF81C784)),
                        const SizedBox(width: 6),
                        _StatBox(label: 'Escalated', count: escalated, color: const Color(0xFFFF8A65)),
                      ],
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                    child: Row(
                      children: _filters.map((f) {
                        final selected = _filter == f['key'];
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(f['label']!),
                            selected: selected,
                            onSelected: (_) => setState(() => _filter = f['key']!),
                            backgroundColor: Colors.grey[200],
                            selectedColor: AppColors.primary,
                            labelStyle: TextStyle(
                              color: selected ? Colors.white : AppColors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            visualDensity: VisualDensity.compact,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  Expanded(
                    child: snapshot.connectionState == ConnectionState.waiting
                        ? const Center(child: CircularProgressIndicator())
                        : leaderGroups.isEmpty
                            ? _EmptyState(
                                filter: _filter,
                                village: user.village,
                                searchQuery: user.role == 'cell_leader' ? _leaderSearch : '',
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                                itemCount: leaderGroups.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 12),
                                itemBuilder: (context, index) {
                                  final group = leaderGroups[index];
                                  return _LeaderReportBanner(
                                    group: group,
                                    onTapReport: (report) => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ReportDetailScreen(report: report),
                                      ),
                                    ),
                                  );
                                },
                              ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _LeaderReportGroup {
  final String leaderId;
  final String leaderName;
  final String village;
  final List<ReportModel> reports;

  const _LeaderReportGroup({
    required this.leaderId,
    required this.leaderName,
    required this.village,
    required this.reports,
  });
}

class _LeaderReportBanner extends StatelessWidget {
  final _LeaderReportGroup group;
  final ValueChanged<ReportModel> onTapReport;

  const _LeaderReportBanner({
    required this.group,
    required this.onTapReport,
  });

  @override
  Widget build(BuildContext context) {
    final total = group.reports.length;
    final pending = group.reports.where((r) => r.status == 'pending').length;
    final inProgress =
        group.reports.where((r) => r.status == 'in-progress').length;
    final resolved = group.reports.where((r) => r.status == 'resolved').length;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F766E), Color(0xFF115E59)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F766E).withValues(alpha: 0.16),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.person_pin_circle_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.village,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        group.leaderName,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '$total reports',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _LeaderStatChip(label: 'Pending', value: pending),
                _LeaderStatChip(label: 'In Progress', value: inProgress),
                _LeaderStatChip(label: 'Resolved', value: resolved),
              ],
            ),
            const SizedBox(height: 12),
            if (group.reports.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'No reports generated yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              )
            else
              Column(
                children: group.reports
                    .map(
                      (report) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => onTapReport(report),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.description_rounded,
                                      color: AppColors.primary,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          report.title.isNotEmpty
                                              ? report.title
                                              : report.category,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          report.category,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: _statusColorFor(report.status)
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      report.status.replaceAll('-', ' ').toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: _statusColorFor(report.status),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
          ],
        ),
      ),
    );
  }

  Color _statusColorFor(String status) {
    switch (status) {
      case 'pending':
        return AppColors.warning;
      case 'in-progress':
        return Colors.blue;
      case 'resolved':
        return AppColors.success;
      case 'escalated':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }
}

class _LeaderStatChip extends StatelessWidget {
  final String label;
  final int value;

  const _LeaderStatChip({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ── Stat Box ────────────────────────────────────────────────────────────────
class _StatBox extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _StatBox(
      {required this.label, required this.count, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style:
                  const TextStyle(fontSize: 9, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Empty State ─────────────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  final String filter;
  final String? village;
  final String searchQuery;

  const _EmptyState({
    required this.filter,
    this.village,
    this.searchQuery = '',
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.description_outlined,
                size: 44,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              searchQuery.trim().isNotEmpty
                  ? 'No reports found for "${searchQuery.trim()}"'
                  : filter == 'all'
                      ? 'No reports yet'
                      : 'No ${filter.replaceAll('-', ' ')} reports',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              searchQuery.trim().isNotEmpty
                  ? 'Try another village leader name or clear the search box.'
                  : filter == 'all'
                      ? 'Reports submitted by citizens in ${village ?? 'your village'} will appear here.'
                      : 'No reports with this status at the moment.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Report Tile ─────────────────────────────────────────────────────────────
class _ReportTile extends StatelessWidget {
  final ReportModel report;
  final String? leaderName;
  final VoidCallback onTap;

  const _ReportTile({
    required this.report,
    required this.onTap,
  });

  Color get _statusColor {
    switch (report.status) {
      case 'pending':
        return AppColors.warning;
      case 'in-progress':
        return Colors.blue;
      case 'resolved':
        return AppColors.success;
      case 'escalated':
        return Colors.orange;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData get _categoryIcon {
    switch (report.category.toLowerCase()) {
      case 'infrastructure':
        return Icons.construction_rounded;
      case 'health':
        return Icons.health_and_safety_rounded;
      case 'security':
        return Icons.security_rounded;
      case 'education':
        return Icons.school_rounded;
      case 'water':
        return Icons.water_drop_rounded;
      case 'electricity':
        return Icons.electric_bolt_rounded;
      default:
        return Icons.description_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Category icon
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: _statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(_categoryIcon, color: _statusColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          report.title.isNotEmpty
                              ? report.title
                              : report.category,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: _statusColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          report.status.replaceAll('-', ' ').toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: _statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    report.category,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textSecondary),
                  ),
                  if (leaderName != null && leaderName!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Village Leader: $leaderName',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                  if (report.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      report.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textMuted),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right,
                color: AppColors.textMuted, size: 18),
          ],
        ),
      ),
    );
  }
}
