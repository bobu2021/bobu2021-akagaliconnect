import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/report_model.dart';
import '../../services/auth_service.dart';
import '../../services/report_service.dart';
import '../../utils/theme.dart';
import '../feedback/feedback_screen.dart';
import '../home/citizen_home.dart';

class ReportDetailScreen extends StatefulWidget {
  final ReportModel report;

  const ReportDetailScreen({super.key, required this.report});

  @override
  State<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends State<ReportDetailScreen> {
  late ReportModel _report;
  String? _assignedStaff;

  @override
  void initState() {
    super.initState();
    _report = widget.report;
  }

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthService>().currentUser;
    final reportService = context.read<ReportService>();
    final isLeader = user?.isLeader ?? false;
    final fmt = DateFormat('dd MMM yyyy, HH:mm');

    final village = _report.location['village'] ?? '';
    final cell = _report.location['cell'] ?? '';
    final sector = _report.location['sector'] ?? '';
    final district = _report.location['district'] ?? '';

    final levels = ['village', 'cell', 'sector', 'district'];
    final currentIdx = levels.indexOf(_report.currentLevel);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Report Detail'),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Status row ──
                  Row(
                    children: [
                      StatusBadge(report: _report),
                      const SizedBox(width: 8),
                      _PriorityBadge(report: _report),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color:
                              AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'LEVEL: ${_report.currentLevel.toUpperCase()}',
                          style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // ── Report Info ──
                  _card(children: [
                    Text(_report.title,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    const Divider(height: 20),
                    Text(
                      _report.description,
                      style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                          height: 1.5),
                    ),
                  ]),
                  const SizedBox(height: 12),

                  // ── Workflow Actions (Leader only) ──
                  if (isLeader)
                    _WorkflowActionsSection(
                      report: _report,
                      reportService: reportService,
                      user: user!,
                      onAssignStaff: (staff) {
                        setState(() => _assignedStaff = staff);
                      },
                      onStatusChanged: (updatedReport) {
                        setState(() => _report = updatedReport);
                      },
                    ),
                  if (isLeader) const SizedBox(height: 12),

                  // ── Location ──
                  _card(children: [
                    _cardTitle('Location'),
                    const SizedBox(height: 8),
                    _infoRow('Village', village),
                    _infoRow('Cell', cell),
                    _infoRow('Sector', sector),
                    _infoRow('District', district),
                  ]),
                  const SizedBox(height: 12),

                  // ── Reported By ──
                  _card(children: [
                    _cardTitle('Reported By'),
                    const SizedBox(height: 8),
                    _infoRow('Name', _report.citizenName),
                    _infoRow('Phone', _report.citizenPhone),
                    _infoRow('Date', fmt.format(_report.createdAt)),
                  ]),
                  const SizedBox(height: 12),

                  // ── Escalation Path ──
                  _card(children: [
                    _cardTitle('Escalation Path'),
                    const SizedBox(height: 12),
                    Row(
                      children:
                          levels.asMap().entries.map((entry) {
                        final i = entry.key;
                        final level = entry.value;
                        final active = i <= currentIdx;
                        return Expanded(
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 6),
                                      decoration: BoxDecoration(
                                        color: active
                                            ? AppColors.primary
                                            : AppColors.border,
                                        borderRadius:
                                            BorderRadius.circular(8),
                                      ),
                                      child: Center(
                                        child: Text(
                                          level[0].toUpperCase() +
                                              level.substring(1),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: active
                                                ? Colors.white
                                                : AppColors.textMuted,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (i < levels.length - 1)
                                Icon(
                                  Icons.chevron_right,
                                  size: 16,
                                  color: i < currentIdx
                                      ? AppColors.primary
                                      : AppColors.border,
                                ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ]),
                  const SizedBox(height: 12),

                  // ── Responses ──
                  _card(children: [
                    _cardTitle('Official Responses'),
                    const SizedBox(height: 8),
                    StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('responses')
                          .where('reportId',
                              isEqualTo: _report.reportId)
                          .orderBy('createdAt')
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                              child: CircularProgressIndicator());
                        }
                        final docs = snapshot.data?.docs ?? [];
                        if (docs.isEmpty) {
                          return const Text(
                            'No official response yet.',
                            style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13),
                          );
                        }
                        return Column(
                          children: docs.map((doc) {
                            final data =
                                doc.data() as Map<String, dynamic>;
                            final ts = data['createdAt'] as Timestamp?;
                            final date = ts != null
                                ? fmt.format(ts.toDate())
                                : '';
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.primary
                                    .withValues(alpha: 0.04),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: AppColors.primary
                                        .withValues(alpha: 0.1)),
                              ),
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        data['responderName'] ?? '',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        data['responderRole'] ?? '',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.primary),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(data['message'] ?? '',
                                      style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textSecondary)),
                                  const SizedBox(height: 4),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: Text(date,
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textMuted)),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ]),

                  // Feedback button for resolved reports (citizen only)
                  if (!isLeader && _report.status == 'resolved') ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FeedbackScreen(
                              reportId: _report.reportId),
                        ),
                      ),
                      icon: const Icon(Icons.star_outline,
                          color: AppColors.primary),
                      label: const Text('Leave Feedback',
                          style: TextStyle(color: AppColors.primary)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.primary),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),

          // ── Leader response input ──
          if (isLeader) _LeaderResponseBar(reportId: _report.reportId),
        ],
      ),
    );
  }

  Widget _card({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _cardTitle(String title) {
    return Text(title,
        style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary));
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textMuted)),
          Text(value,
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  void _showEscalateDialog(
      BuildContext context, ReportService service, String userId) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Escalate Report'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
              hintText: 'Reason for escalation...'),
          maxLines: 3,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary),
            onPressed: () async {
              Navigator.pop(context);
              await service.escalateReport(
                reportId: _report.reportId,
                fromLevel: _report.currentLevel,
                escalatedBy: userId,
                reason: controller.text.trim(),
              );
            },
            child: const Text('Escalate'),
          ),
        ],
      ),
    );
  }
}

// ── Workflow Actions Section ────────────────────────────────────────────
class _WorkflowActionsSection extends StatefulWidget {
  final ReportModel report;
  final ReportService reportService;
  final dynamic user;
  final Function(String staff) onAssignStaff;
  final Function(ReportModel report) onStatusChanged;

  const _WorkflowActionsSection({
    required this.report,
    required this.reportService,
    required this.user,
    required this.onAssignStaff,
    required this.onStatusChanged,
  });

  @override
  State<_WorkflowActionsSection> createState() =>
      _WorkflowActionsSectionState();
}

class _WorkflowActionsSectionState extends State<_WorkflowActionsSection> {
  String? _selectedStaff;
  bool _isUpdating = false;

  final staffOptions = ['Technician', 'Nurse', 'Security'];

  Future<void> _updateStatus(String newStatus) async {
    if (_isUpdating) return;
    setState(() => _isUpdating = true);
    try {
      await widget.reportService.updateStatus(
          widget.report.reportId, newStatus);
      widget.onStatusChanged(widget.report
          .copyWith(status: newStatus as String?));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Report marked as $newStatus')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _assignStaff(String staff) async {
    if (_isUpdating) return;
    setState(() => _isUpdating = true);
    try {
      await FirebaseFirestore.instance
          .collection('reports')
          .doc(widget.report.reportId)
          .update({
            'assignedStaff': staff,
            'assignedAt': FieldValue.serverTimestamp(),
          });
      widget.onAssignStaff(staff);
      setState(() => _selectedStaff = staff);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Assigned to $staff')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  void _showEscalateDialog() {
    final reasonCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Escalate to Admin'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Provide details for escalation:',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Reason for escalation *',
                hintText: 'Explain why this needs escalation',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange),
            onPressed: () {
              if (reasonCtrl.text.trim().isEmpty) return;
              Navigator.pop(context);
              _updateStatus('escalated');
            },
            child: const Text('Escalate',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.success.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.assignment_rounded,
                  color: AppColors.success, size: 18),
              SizedBox(width: 8),
              Text(
                'Workflow Actions',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Action buttons in 2x2 grid
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  icon: Icons.check_circle_outline,
                  label: 'Approve',
                  color: AppColors.success,
                  isLoading: _isUpdating,
                  onTap: () => _updateStatus('resolved'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionButton(
                  icon: Icons.cancel_outlined,
                  label: 'Reject',
                  color: AppColors.error,
                  isLoading: _isUpdating,
                  onTap: () => _updateStatus('rejected'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  icon: Icons.comment_outlined,
                  label: 'Comment',
                  color: Colors.blue,
                  isLoading: false,
                  onTap: () {
                    // Scroll to response input
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Scroll down to add your response'),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionButton(
                  icon: Icons.arrow_upward_rounded,
                  label: 'Escalate',
                  color: Colors.orange,
                  isLoading: _isUpdating,
                  onTap: _showEscalateDialog,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Assign to staff section
          const Text(
            'Assign to Staff',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: staffOptions
                .map((staff) => Expanded(
                      child: GestureDetector(
                        onTap: () => _assignStaff(staff),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 8),
                          decoration: BoxDecoration(
                            color: _selectedStaff == staff
                                ? AppColors.primary
                                : AppColors.primary
                                    .withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _selectedStaff == staff
                                  ? AppColors.primary
                                  : AppColors.primary
                                      .withValues(alpha: 0.2),
                            ),
                          ),
                          child: Center(
                            child: Text(
                              staff,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _selectedStaff == staff
                                    ? Colors.white
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ))
                .toList()
                .expand((widget) =>
                    [widget, const SizedBox(width: 6)])
                .toList()
              ..removeLast(),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isLoading;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor:
                      AlwaysStoppedAnimation<Color>(color),
                ),
              )
            else
              Icon(icon, size: 18, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _PriorityBadge extends StatelessWidget {
  final ReportModel report;

  const _PriorityBadge({required this.report});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: report.priorityColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '${report.priorityLabel} PRIORITY',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: report.priorityColor,
        ),
      ),
    );
  }
}

class _LeaderResponseBar extends StatefulWidget {
  final String reportId;

  const _LeaderResponseBar({required this.reportId});

  @override
  State<_LeaderResponseBar> createState() => _LeaderResponseBarState();
}

class _LeaderResponseBarState extends State<_LeaderResponseBar> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() => _sending = true);
    final user = context.read<AuthService>().currentUser!;
    await context.read<ReportService>().addResponse(
          reportId: widget.reportId,
          responderId: user.uid,
          responderName: user.fullName,
          responderRole: user.displayRole,
          message: text,
        );
    _controller.clear();
    setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 10,
        bottom: MediaQuery.of(context).viewInsets.bottom + 12,
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              decoration: InputDecoration(
                hintText: 'Write a response...',
                filled: true,
                fillColor: AppColors.background,
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(color: AppColors.primary),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _sending ? null : _send,
            child: Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: _sending
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.send, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
