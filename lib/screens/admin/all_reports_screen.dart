import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/report_model.dart';
import '../../utils/theme.dart';
import '../report/report_detail_screen.dart';

class AllReportsScreen extends StatefulWidget {
  const AllReportsScreen({super.key});

  @override
  State<AllReportsScreen> createState() => _AllReportsScreenState();
}

class _AllReportsScreenState extends State<AllReportsScreen> {
  String _selectedFilter = 'all';

  final _filters = [
    {'key': 'all', 'label': 'All'},
    {'key': 'pending', 'label': 'Pending'},
    {'key': 'in-progress', 'label': 'In Progress'},
    {'key': 'escalated', 'label': 'Escalated'},
    {'key': 'resolved', 'label': 'Resolved'},
    {'key': 'rejected', 'label': 'Rejected'},
  ];

  Color _statusColor(String status) {
    switch (status) {
      case 'pending':
        return AppColors.warning;
      case 'in-progress':
        return Colors.blue;
      case 'escalated':
        return AppColors.error;
      case 'resolved':
        return AppColors.success;
      case 'rejected':
        return Colors.grey;
      default:
        return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('All Reports')),
      body: Column(
        children: [
          // ── Filter tabs ──
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: _filters.map((f) {
                  final sel = _selectedFilter == f['key'];
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () =>
                          setState(() => _selectedFilter = f['key']!),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: sel ? AppColors.primary : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: sel
                                  ? AppColors.primary
                                  : AppColors.border),
                        ),
                        child: Text(f['label']!,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: sel
                                  ? Colors.white
                                  : AppColors.textSecondary,
                            )),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          // ── Single stream — filter client-side ──
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('reports')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final allDocs = snapshot.data?.docs ?? [];

                // Client-side filter — no composite index required
                final docs = _selectedFilter == 'all'
                    ? allDocs
                    : allDocs
                        .where((d) =>
                            (d.data() as Map<String, dynamic>)['status'] ==
                            _selectedFilter)
                        .toList();

                // Count badges
                final counts = <String, int>{};
                for (final d in allDocs) {
                  final s = (d.data() as Map<String, dynamic>)['status']
                          as String? ??
                      '';
                  counts[s] = (counts[s] ?? 0) + 1;
                }

                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.inbox_outlined,
                            size: 56, color: AppColors.textMuted),
                        const SizedBox(height: 12),
                        Text(
                          _selectedFilter == 'all'
                              ? 'No reports yet.'
                              : 'No ${_selectedFilter.replaceAll('-', ' ')} reports.',
                          style: const TextStyle(
                              fontSize: 15,
                              color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  );
                }

                return Column(
                  children: [
                    // Summary counts bar
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                      child: Row(
                        children: [
                          Text(
                            '${docs.length} report${docs.length != 1 ? 's' : ''}',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary),
                          ),
                          const Spacer(),
                          if (_selectedFilter != 'all')
                            Text(
                              'of ${allDocs.length} total',
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary),
                            ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: docs.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 12),
                        itemBuilder: (context, i) {
                          final doc = docs[i];
                          final report = ReportModel.fromFirestore(doc);
                          return _ReportCard(
                            report: report,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ReportDetailScreen(report: report),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Detailed report card ───────────────────────────────────────────────────
class _ReportCard extends StatelessWidget {
  final ReportModel report;
  final VoidCallback onTap;

  const _ReportCard({required this.report, required this.onTap});

  Color get _statusColor {
    switch (report.status) {
      case 'pending':
        return AppColors.warning;
      case 'in-progress':
        return Colors.blue;
      case 'escalated':
        return AppColors.error;
      case 'resolved':
        return AppColors.success;
      case 'rejected':
        return Colors.grey;
      default:
        return AppColors.textMuted;
    }
  }

  String get _levelLabel {
    switch (report.currentLevel) {
      case 'village':
        return 'Village Level';
      case 'cell':
        return 'Cell Level';
      case 'sector':
        return 'Sector Level';
      case 'district':
        return 'District Level';
      default:
        return report.currentLevel;
    }
  }

  String _formatDate(DateTime dt) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final loc = report.location;
    final village = loc['village'] as String? ?? '';
    final cell = loc['cell'] as String? ?? '';
    final sector = loc['sector'] as String? ?? '';
    final district = loc['district'] as String? ?? '';

    final locationParts =
        [village, cell, sector, district].where((s) => s.isNotEmpty).toList();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: report.status == 'resolved'
                ? AppColors.success.withValues(alpha: 0.35)
                : report.status == 'escalated'
                    ? AppColors.error.withValues(alpha: 0.35)
                    : AppColors.border,
          ),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Top header band ─────────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: _statusColor.withValues(alpha: 0.06),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(14),
                  topRight: Radius.circular(14),
                ),
              ),
              child: Row(
                children: [
                  // Category chip
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(report.category,
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary),
                        overflow: TextOverflow.ellipsis),
                  ),
                  const Spacer(),
                  // Status badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: _statusColor.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      report.status.replaceAll('-', ' ').toUpperCase(),
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _statusColor),
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Title ──────────────────────────────────────────────
                  if (report.title.isNotEmpty) ...[
                    Text(report.title,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: 4),
                  ],

                  // ── Description ─────────────────────────────────────────
                  Text(report.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.textSecondary)),

                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 12),

                  // ── Citizen info ─────────────────────────────────────────
                  _InfoRow(
                    icon: Icons.person_outline,
                    iconColor: Colors.indigo,
                    label: 'Citizen',
                    value: report.citizenName.isNotEmpty
                        ? report.citizenName
                        : 'Unknown',
                  ),
                  if (report.citizenPhone.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _InfoRow(
                      icon: Icons.phone_outlined,
                      iconColor: Colors.teal,
                      label: 'Phone',
                      value: report.citizenPhone,
                    ),
                  ],
                  const SizedBox(height: 6),

                  // ── Location ─────────────────────────────────────────────
                  _InfoRow(
                    icon: Icons.place_outlined,
                    iconColor: Colors.orange,
                    label: 'Location',
                    value: locationParts.isNotEmpty
                        ? locationParts.join(' → ')
                        : 'Not set',
                  ),
                  const SizedBox(height: 6),

                  // ── Handler level ─────────────────────────────────────────
                  _InfoRow(
                    icon: Icons.manage_accounts_outlined,
                    iconColor: Colors.deepPurple,
                    label: 'Handler',
                    value: _levelLabel,
                  ),

                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 10),

                  // ── Bottom row: date + priority + chevron ─────────────────
                  Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined,
                          size: 12, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text(_formatDate(report.createdAt),
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textMuted)),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: report.priorityColor
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.flag_outlined,
                                size: 11,
                                color: report.priorityColor),
                            const SizedBox(width: 3),
                            Text(report.priorityLabel,
                                style: TextStyle(
                                    fontSize: 11,
                                    color: report.priorityColor,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.chevron_right,
                          size: 18, color: AppColors.textMuted),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Small helper row ───────────────────────────────────────────────────────
class _InfoRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 14, color: iconColor),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 64,
          child: Text(label,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary)),
        ),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textPrimary),
              overflow: TextOverflow.ellipsis,
              maxLines: 2),
        ),
      ],
    );
  }
}
