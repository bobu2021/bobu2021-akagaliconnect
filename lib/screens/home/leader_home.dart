import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/report_model.dart';
import '../../models/task_model.dart';
import '../../services/app_settings_service.dart';
import '../../services/auth_service.dart';
import '../../services/report_service.dart';
import '../../utils/app_strings.dart';
import '../../utils/theme.dart';
import '../../widgets/app_drawer.dart';
import '../home/escalations_screen.dart';
import '../home/leader_notifications_screen.dart';
import '../home/village_reports_screen.dart';
import '../navigation_state.dart';
import '../report/report_detail_screen.dart';

class LeaderHome extends StatefulWidget {
  const LeaderHome({super.key});

  @override
  State<LeaderHome> createState() => _LeaderHomeState();
}

class _LeaderHomeState extends State<LeaderHome>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _areaFilter = 'all';
  String _taskFilter = 'all';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    final reportService = context.read<ReportService>();
    final language = context.watch<AppSettingsService>().language;
    String t(String key, {Map<String, String>? params}) =>
        AppStrings.tr(language, key, params: params);
    final filters = [
      {'key': 'all', 'label': t('all')},
      {'key': 'pending', 'label': t('pending')},
      {'key': 'in-progress', 'label': t('inProgress')},
      {'key': 'escalated', 'label': t('escalated')},
      {'key': 'resolved', 'label': t('resolved')},
    ];

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: AppDrawer(user: user),

      // ── App Bar ─────────────────────────────────────────────────────────
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  user.initials,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.displayRole,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
                if (user.isCellLeader && user.cell != null)
                  Text('Cell: ${user.cell}',
                      style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.8)))
                else if (user.village != null)
                  Text(user.village!,
                      style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.8))),
              ],
            ),
          ],
        ),
        actions: [
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('notifications')
                .where('recipientId', isEqualTo: user.uid)
                .where('read', isEqualTo: false)
                .snapshots(),
            builder: (context, snap) {
              final unread = snap.data?.docs.length ?? 0;
              return Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications_outlined),
                    tooltip: t('notifications'),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const LeaderNotificationsScreen()),
                    ),
                  ),
                  if (unread > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: const BoxDecoration(
                            color: Colors.red, shape: BoxShape.circle),
                        child: Center(
                          child: Text(
                            unread > 9 ? '9+' : '$unread',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          labelStyle:
              const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          tabs: [
            Tab(text: t('areaReports')),
            Tab(text: t('myTasks')),
          ],
        ),
      ),

      // NestedScrollView: header (stats/overview) scrolls freely;
      // TabBarView always fills the remaining viewport.
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverToBoxAdapter(
            child: Column(
              children: [
                // ── Stats bar (cell leaders only) ─────────────────────────
                if (user.isCellLeader)
                  _StatsBar(reportService: reportService, user: user),

                // ── Village Leader Overview (village leaders only) ─────────
                if (!user.isCellLeader)
                  _VillageLeaderOverview(
                    user: user,
                    reportService: reportService,
                    context: context,
                  ),
              ],
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            // ── TAB 1: Area Reports ──────────────────────────────────
            _AreaReportsTab(
              user: user,
              reportService: reportService,
              filter: _areaFilter,
              filters: filters,
              onFilterChanged: (f) => setState(() => _areaFilter = f),
            ),

            // ── TAB 2: My Tasks ──────────────────────────────────────
            _MyTasksTab(
              user: user,
              reportService: reportService,
              filter: _taskFilter,
              filters: filters,
              onFilterChanged: (f) => setState(() => _taskFilter = f),
            ),
          ],
        ),
      ),
    );
  }
}

// ── TAB 1: Area Reports ────────────────────────────────────────────────────
class _AreaReportsTab extends StatelessWidget {
  final dynamic user;
  final ReportService reportService;
  final String filter;
  final List<Map<String, String>> filters;
  final ValueChanged<String> onFilterChanged;

  const _AreaReportsTab({
    required this.user,
    required this.reportService,
    required this.filter,
    required this.filters,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ReportModel>>(
      stream: reportService.getLeaderReports(
        role: user.role,
        village: user.village ?? '',
        cell: user.cell ?? '',
        sector: user.sector ?? '',
        district: user.district ?? '',
      ),
      builder: (context, snapshot) {
        final allReports = snapshot.data ?? [];
        final filtered = filter == 'all'
            ? allReports
            : allReports.where((r) => r.status == filter).toList();

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Track Village Reports (cell leaders only) ────────────────
              if (user.isCellLeader)
                _TrackReportsBanner(
                  reportService: reportService,
                  user: user,
                ),

              // ── My Responsibilities card ─────────────────────────────────
              Container(
                margin: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.assignment_ind_rounded,
                              color: AppColors.primary, size: 16),
                        ),
                        const SizedBox(width: 8),
                        Builder(
                          builder: (ctx) {
                            final language =
                                context.watch<AppSettingsService>().language;
                            String t(String key,
                                    {Map<String, String>? params}) =>
                                AppStrings.tr(language, key, params: params);
                            return Text(
                              t('taskManagement'),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _ResponsibilityItem(
                      icon: Icons.checklist_rounded,
                      title: 'Review Reports',
                      description: user.isCellLeader
                          ? 'Check reports from all villages in your cell'
                          : 'Review reports from citizens in your village',
                    ),
                    const SizedBox(height: 6),
                    _ResponsibilityItem(
                      icon: Icons.assignment_rounded,
                      title: 'Assign Task',
                      description: user.isCellLeader
                          ? 'Delegate tasks to village leaders'
                          : 'Assign work and track progress',
                    ),
                    const SizedBox(height: 6),
                    _ResponsibilityItem(
                      icon: Icons.warning_rounded,
                      title: 'Escalate',
                      description: user.isCellLeader
                          ? 'Send critical problems to admin'
                          : 'Escalate urgent issues to cell leader',
                    ),
                    if (user.isCellLeader) ...[
                      const SizedBox(height: 6),
                      const _ResponsibilityBullet(
                        icon: Icons.people_rounded,
                        text: 'Manage village leaders in your cell area',
                      ),
                      const SizedBox(height: 4),
                      const _ResponsibilityBullet(
                        icon: Icons.bar_chart_rounded,
                        text: 'Track performance and generate reports',
                      ),
                    ],
                  ],
                ),
              ),

              // Filter chips
              _FilterRow(
                filters: filters,
                selected: filter,
                onChanged: onFilterChanged,
              ),
              // List
              if (snapshot.connectionState == ConnectionState.waiting)
                const Center(child: CircularProgressIndicator())
              else if (filtered.isEmpty)
                _EmptyState(
                  icon: Icons.inbox_outlined,
                  message: filter == 'all'
                      ? 'No reports in your area yet.'
                      : 'No ${filter.replaceAll('-', ' ')} reports.',
                  sub: filter == 'all'
                      ? user.role == 'cell_leader'
                          ? 'Reports from all villages in ${user.cell ?? 'your cell'} will appear here.'
                          : 'Reports from citizens in ${user.village ?? 'your village'} will appear here.'
                      : null,
                  actionLabel: user.role == 'cell_leader' && filter == 'all'
                      ? 'Open Track Village Reports'
                      : null,
                  onAction: user.role == 'cell_leader' && filter == 'all'
                      ? () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const VillageReportsScreen(),
                            ),
                          )
                      : null,
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final report = filtered[i];
                    final isCellLeader = user.role == 'cell_leader';
                    final atCellLevel = report.currentLevel == 'cell';
                    final atVillageLevel = report.currentLevel == 'village';

                    // Cell leader: can only act on reports escalated to cell level.
                    // Village leader: can act on their village-level reports + escalate.
                    return _ReportCard(
                      report: report,
                      userRole: user.role,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ReportDetailScreen(report: report),
                        ),
                      ),
                      onMarkInProgress: (!isCellLeader && atVillageLevel ||
                                  isCellLeader && atCellLevel) &&
                              report.status == 'pending'
                          ? () => reportService.updateStatus(
                              report.reportId, 'in-progress')
                          : null,
                      onMarkResolved: (!isCellLeader && atVillageLevel ||
                                  isCellLeader && atCellLevel) &&
                              report.status != 'resolved' &&
                              report.status != 'rejected'
                          ? () => reportService.updateStatus(
                              report.reportId, 'resolved')
                          : null,
                      onEscalate: ((atVillageLevel &&
                                  !isCellLeader &&
                                  report.status != 'resolved' &&
                                  report.status != 'rejected') ||
                              (atCellLevel &&
                                  isCellLeader &&
                                  report.status != 'resolved' &&
                                  report.status != 'rejected'))
                          ? () => _showEscalateDialog(
                              context, reportService, report, user)
                          : null,
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  void _showEscalateDialog(BuildContext context, ReportService service,
      ReportModel report, dynamic currentUser) {
    final reasonCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Escalate Report'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Escalate "${report.title.isNotEmpty ? report.title : report.category}" to the next level?',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Reason for escalation *',
                hintText: 'Explain why this needs to be escalated',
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
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () {
              if (reasonCtrl.text.trim().isEmpty) return;
              Navigator.pop(context);
              service.escalateReport(
                reportId: report.reportId,
                fromLevel: report.currentLevel,
                escalatedBy: currentUser.uid,
                reason: reasonCtrl.text.trim(),
              );
            },
            child:
                const Text('Escalate', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

// ── TAB 2: My Tasks ────────────────────────────────────────────────────────
class _MyTasksTab extends StatelessWidget {
  final dynamic user;
  final ReportService reportService;
  final String filter;
  final List<Map<String, String>> filters;
  final ValueChanged<String> onFilterChanged;

  static const List<Map<String, String>> _taskFilters = [
    {'key': 'all', 'label': 'All'},
    {'key': 'pending', 'label': 'Pending'},
    {'key': 'in-progress', 'label': 'In Progress'},
    {'key': 'escalated', 'label': 'Escalated'},
    {'key': 'completed', 'label': 'Completed'},
  ];

  const _MyTasksTab({
    required this.user,
    required this.reportService,
    required this.filter,
    required this.filters,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    // Cell leaders see tasks they assigned to village leaders.
    // Village leaders see tasks assigned to them.
    final taskStream = user.isCellLeader
        ? FirebaseFirestore.instance
            .collection('tasks')
            .where('assignedBy', isEqualTo: user.uid as String)
            .snapshots()
        : FirebaseFirestore.instance
            .collection('tasks')
            .where('assignedTo', isEqualTo: user.uid as String)
            .snapshots();

    return StreamBuilder<QuerySnapshot>(
      stream: taskStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Error loading tasks: ${snapshot.error}',
                  style: const TextStyle(color: Colors.red, fontSize: 13)),
            ),
          );
        }
        final docs = snapshot.data?.docs ?? [];
        final allTasks = docs.map((d) => TaskModel.fromFirestore(d)).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

        final filtered = filter == 'all'
            ? allTasks
            : allTasks.where((t) => t.status == filter).toList();

        final total = allTasks.length;
        final completed = allTasks.where((t) => t.status == 'completed').length;

        return Column(
          children: [
            // Progress banner
            if (total > 0)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.task_alt_outlined,
                          color: AppColors.primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$completed of $total tasks completed',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: total == 0 ? 0 : completed / total,
                              backgroundColor: AppColors.border,
                              color: AppColors.success,
                              minHeight: 6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${total == 0 ? 0 : ((completed / total) * 100).round()}%',
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.success),
                    ),
                  ],
                ),
              ),

            // Filter chips (task-specific)
            _FilterRow(
              filters: _taskFilters,
              selected: filter,
              onChanged: onFilterChanged,
            ),

            // List
            Expanded(
              child: snapshot.connectionState == ConnectionState.waiting
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? SingleChildScrollView(
                          child: _EmptyState(
                            icon: Icons.assignment_outlined,
                            message: allTasks.isEmpty
                                ? 'No tasks assigned to you yet.'
                                : 'No ${filter.replaceAll('-', ' ')} tasks.',
                            sub: allTasks.isEmpty
                                ? 'When a cell leader assigns tasks to you, they will appear here.'
                                : null,
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, i) =>
                              _TaskCard(task: filtered[i]),
                        ),
            ),
          ],
        );
      },
    );
  }
}

// ── Task card ──────────────────────────────────────────────────────────────
class _TaskCard extends StatefulWidget {
  final TaskModel task;
  const _TaskCard({required this.task});

  @override
  State<_TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<_TaskCard> {
  bool _isUpdating = false;

  Color _statusColor(String s) {
    switch (s) {
      case 'pending':
        return AppColors.warning;
      case 'in-progress':
        return Colors.blue;
      case 'escalated':
        return Colors.orange;
      case 'completed':
        return AppColors.success;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Future<void> _doUpdate(String newStatus) async {
    if (_isUpdating) return;
    setState(() => _isUpdating = true);
    try {
      final updates = <String, dynamic>{'status': newStatus};
      if (newStatus == 'completed') {
        updates['completedAt'] = FieldValue.serverTimestamp();
      }
      await FirebaseFirestore.instance
          .collection('tasks')
          .doc(widget.task.id)
          .update(updates);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _escalateTask() async {
    final reasonCtrl = TextEditingController();
    return showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Escalate Task'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Escalate "${widget.task.title}" to cell leader?',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Reason for escalation *',
                hintText: 'Explain why this task needs escalation',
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
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () {
              if (reasonCtrl.text.trim().isEmpty) return;
              Navigator.pop(context);
              _updateTaskEscalation(reasonCtrl.text.trim());
            },
            child:
                const Text('Escalate', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _updateTaskEscalation(String reason) async {
    if (_isUpdating) return;
    setState(() => _isUpdating = true);
    try {
      await FirebaseFirestore.instance
          .collection('tasks')
          .doc(widget.task.id)
          .update({
        'status': 'escalated',
        'escalatedReason': reason,
        'escalatedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Task escalated to cell leader'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final color = _statusColor(task.status);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: task.status == 'completed'
              ? AppColors.success.withValues(alpha: 0.4)
              : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.07),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(task.title,
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary)),
                      const SizedBox(height: 3),
                      Builder(builder: (ctx) {
                        final u = context.read<AuthService>().currentUser;
                        final isCellLeader = u?.isCellLeader ?? false;
                        return Text(
                          isCellLeader
                              ? 'Assigned to ${task.assignedToName}'
                              : 'Assigned by ${task.assignedByName}',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textSecondary),
                        );
                      }),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    task.status.replaceAll('-', ' ').toUpperCase(),
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: color),
                  ),
                ),
              ],
            ),
          ),
          // Body
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.description,
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.textSecondary)),
                if (task.status == 'pending') ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ActionButton(
                          label: 'Start Working',
                          icon: Icons.play_arrow_rounded,
                          color: Colors.blue,
                          onTap: () => _doUpdate('in-progress'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ActionButton(
                          label: 'Escalate',
                          icon: Icons.arrow_upward_rounded,
                          color: Colors.orange,
                          onTap: _escalateTask,
                        ),
                      ),
                    ],
                  ),
                ] else if (task.status == 'in-progress') ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ActionButton(
                          label: 'Mark Complete',
                          icon: Icons.check_circle_outline,
                          color: AppColors.success,
                          onTap: () => _doUpdate('completed'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ActionButton(
                          label: 'Escalate',
                          icon: Icons.arrow_upward_rounded,
                          color: Colors.orange,
                          onTap: _escalateTask,
                        ),
                      ),
                    ],
                  ),
                ] else if (task.status == 'escalated') ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: Colors.orange.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.arrow_upward,
                                color: Colors.orange, size: 16),
                            SizedBox(width: 6),
                            Text('Escalated',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.orange)),
                          ],
                        ),
                        if (task.escalatedReason != null &&
                            task.escalatedReason!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            task.escalatedReason!,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                ] else if (task.status == 'completed') ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.check_circle,
                          color: AppColors.success, size: 15),
                      const SizedBox(width: 6),
                      Text(
                        task.completedAt != null
                            ? 'Completed ${task.completedAt!.day}/${task.completedAt!.month}/${task.completedAt!.year}'
                            : 'Completed',
                        style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.success,
                            fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Shared widgets ─────────────────────────────────────────────────────────

class _FilterRow extends StatelessWidget {
  final List<Map<String, String>> filters;
  final String selected;
  final ValueChanged<String> onChanged;

  const _FilterRow({
    required this.filters,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: filters.map((f) {
            final sel = selected == f['key'];
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => onChanged(f['key']!),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: sel ? AppColors.primary : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: sel ? AppColors.primary : AppColors.border),
                  ),
                  child: Text(f['label']!,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: sel ? Colors.white : AppColors.textSecondary)),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? sub;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _EmptyState({
    required this.icon,
    required this.message,
    this.sub,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 60, color: AppColors.textMuted),
            const SizedBox(height: 14),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary)),
            if (sub != null) ...[
              const SizedBox(height: 8),
              Text(sub!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.textMuted)),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.track_changes_outlined, size: 16),
                label: Text(actionLabel!),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  textStyle: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Stats bar (cell leaders) ──────────────────────────────────────────────────
class _StatsBar extends StatelessWidget {
  final ReportService reportService;
  final dynamic user;

  const _StatsBar({required this.reportService, required this.user});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ReportModel>>(
      stream: reportService.getLeaderReports(
        role: user.role,
        village: user.village ?? '',
        cell: user.cell ?? '',
        sector: user.sector ?? '',
        district: user.district ?? '',
      ),
      builder: (context, snapshot) {
        final reports = snapshot.data ?? [];
        final now = DateTime.now();
        final weekAgo = now.subtract(const Duration(days: 7));

        final thisWeek =
            reports.where((r) => r.createdAt.isAfter(weekAgo)).length;
        final urgent = reports
            .where((r) =>
                (r.priority == 'critical' || r.priority == 'high') &&
                r.status != 'resolved' &&
                r.status != 'rejected')
            .length;
        final overdue = reports.where((r) {
          if (r.status == 'resolved' || r.status == 'rejected') return false;
          return now.difference(r.createdAt).inHours > 48;
        }).length;
        final resolved = reports
            .where((r) => r.status == 'resolved' && r.resolvedAt != null)
            .toList();
        final avgHours = resolved.isEmpty
            ? 0.0
            : resolved
                    .map((r) => r.resolvedAt!.difference(r.createdAt).inHours)
                    .reduce((a, b) => a + b) /
                resolved.length;

        return Container(
          color: AppColors.primary,
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
          child: Column(
            children: [
              Row(
                children: [
                  _MetricCard(
                      label: 'This Week',
                      value: '$thisWeek',
                      icon: Icons.calendar_today,
                      color: Colors.lightBlue),
                  const SizedBox(width: 4),
                  _MetricCard(
                      label: 'Urgent',
                      value: '$urgent',
                      icon: Icons.priority_high,
                      color: AppColors.error),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  _MetricCard(
                      label: 'Overdue',
                      value: '$overdue',
                      icon: Icons.warning_outlined,
                      color: Colors.orange),
                  const SizedBox(width: 4),
                  _MetricCard(
                      label: 'Avg Resolution',
                      value: avgHours < 24
                          ? '${avgHours.toStringAsFixed(1)}h'
                          : '${(avgHours / 24).toStringAsFixed(1)}d',
                      icon: Icons.schedule,
                      color: AppColors.success),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 14),
            const SizedBox(height: 2),
            Text(value,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700, color: color)),
            Text(label,
                style: const TextStyle(
                    fontSize: 7,
                    fontWeight: FontWeight.w500,
                    color: Colors.white70),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

/// Shared card used in Area Reports and My Tasks tabs.
class _ReportCard extends StatelessWidget {
  final ReportModel report;
  final VoidCallback onTap;
  final VoidCallback? onMarkInProgress;
  final VoidCallback? onMarkResolved;
  final VoidCallback? onEscalate;
  final bool showAssignedBadge;
  final String? userRole;

  const _ReportCard({
    required this.report,
    required this.onTap,
    this.onMarkInProgress,
    this.onMarkResolved,
    this.onEscalate,
    this.userRole,
  });

  @override
  Widget build(BuildContext context) {
    final village = report.location['village'] ?? '';
    final cell = report.location['cell'] ?? '';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: report.status == 'resolved'
                ? AppColors.success.withValues(alpha: 0.4)
                : AppColors.border,
          ),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: category + citizen name + status badge
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
                if (showAssignedBadge) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text('ASSIGNED',
                        style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: AppColors.warning)),
                  ),
                ],
                const Spacer(),
                StatusBadge(report: report),
              ],
            ),
            const SizedBox(height: 8),

            // Title / description
            if (report.title.isNotEmpty)
              Text(report.title,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary)),
            Text(report.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 8),

            // Location + priority
            Row(
              children: [
                const Icon(Icons.place_outlined,
                    size: 12, color: AppColors.textMuted),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    [village, cell].where((s) => s.isNotEmpty).join(', '),
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textMuted),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(Icons.flag_outlined,
                    size: 12, color: report.priorityColor),
                const SizedBox(width: 3),
                Text(report.priorityLabel,
                    style: TextStyle(
                        fontSize: 11,
                        color: report.priorityColor,
                        fontWeight: FontWeight.w600)),
              ],
            ),

            // Monitoring badge for cell leader watching village-level reports
            if (userRole == 'cell_leader' &&
                report.currentLevel == 'village' &&
                onMarkInProgress == null &&
                onMarkResolved == null) ...[
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.blueGrey.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: Colors.blueGrey.withValues(alpha: 0.3)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.visibility_outlined,
                            size: 13, color: Colors.blueGrey),
                        SizedBox(width: 4),
                        Text('Monitoring — Village Leader handling',
                            style: TextStyle(
                                fontSize: 11,
                                color: Colors.blueGrey,
                                fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (onEscalate != null)
                    _ActionButton(
                      label: 'Escalate',
                      icon: Icons.arrow_upward,
                      color: Colors.orange,
                      onTap: onEscalate!,
                    ),
                ],
              ),
            ]
            // Action buttons for village leader or cell leader on escalated reports
            else if (onMarkInProgress != null ||
                onMarkResolved != null ||
                onEscalate != null) ...[
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (onMarkInProgress != null)
                    _ActionButton(
                      label: 'In Progress',
                      icon: Icons.autorenew,
                      color: Colors.blue,
                      onTap: onMarkInProgress!,
                    ),
                  if (onMarkInProgress != null &&
                      (onMarkResolved != null || onEscalate != null))
                    const SizedBox(width: 8),
                  if (onMarkResolved != null)
                    _ActionButton(
                      label: 'Resolve',
                      icon: Icons.check_circle_outline,
                      color: AppColors.success,
                      onTap: onMarkResolved!,
                    ),
                  if (onMarkResolved != null && onEscalate != null)
                    const SizedBox(width: 8),
                  if (onEscalate != null)
                    _ActionButton(
                      label: 'Escalate',
                      icon: Icons.arrow_upward,
                      color: Colors.orange,
                      onTap: onEscalate!,
                    ),
                  const Spacer(),
                  const Icon(Icons.chevron_right,
                      size: 18, color: AppColors.textMuted),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(label,
                style: TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }
}

class _ResponsibilityBullet extends StatelessWidget {
  final IconData icon;
  final String text;

  const _ResponsibilityBullet({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.primary, size: 14),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ResponsibilityItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback? onTap;

  const _ResponsibilityItem({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(Icons.check, color: AppColors.success, size: 16),
          ),
        ],
      ),
    );
  }
}

// ── Village Leader Overview Card ─────────────────────────────────────────────
class _VillageLeaderOverview extends StatelessWidget {
  final dynamic user;
  final ReportService reportService;
  final BuildContext context;

  const _VillageLeaderOverview({
    required this.user,
    required this.reportService,
    required this.context,
  });

  @override
  Widget build(BuildContext outerContext) {
    return StreamBuilder<List<ReportModel>>(
      stream: reportService.getLeaderReports(
        role: user.role,
        village: user.village ?? '',
        cell: user.cell ?? '',
        sector: user.sector ?? '',
        district: user.district ?? '',
      ),
      builder: (ctx, snapshot) {
        final reports = snapshot.data ?? [];
        final pending = reports.where((r) => r.status == 'pending').length;
        final resolved = reports.where((r) => r.status == 'resolved').length;
        final escalated = reports.where((r) => r.status == 'escalated').length;

        return Container(
          margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              // ── Header ──────────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF1B5E20), Color(0xFF388E3C)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.home_work_rounded,
                          color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.village ?? 'My Village',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (user.cell != null) 'Cell: ${user.cell}',
                              if (user.sector != null) user.sector,
                            ].join(' · '),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Live indicator
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, size: 7, color: Color(0xFF69F0AE)),
                          SizedBox(width: 4),
                          Text('LIVE',
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ── Stats Row ────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _OverviewStat(
                      label: 'Total',
                      value: reports.length,
                      icon: Icons.description_rounded,
                      color: const Color(0xFF1565C0),
                    ),
                    _OverviewStat(
                      label: 'Pending',
                      value: pending,
                      icon: Icons.pending_outlined,
                      color: const Color(0xFFF57F17),
                    ),
                    _OverviewStat(
                      label: 'Resolved',
                      value: resolved,
                      icon: Icons.check_circle_outline,
                      color: const Color(0xFF2E7D32),
                    ),
                    _OverviewStat(
                      label: 'Escalated',
                      value: escalated,
                      icon: Icons.arrow_upward_rounded,
                      color: const Color(0xFFD84315),
                    ),
                  ],
                ),
              ),

              // ── Quick Actions ────────────────────────────────────────────
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 0),
                child: Divider(height: 1),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Row(
                  children: [
                    _QuickAction(
                      icon: Icons.description_rounded,
                      label: 'Reports',
                      color: const Color(0xFF1565C0),
                      onTap: () => Navigator.push(
                        outerContext,
                        MaterialPageRoute(
                            builder: (_) => const VillageReportsScreen()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _QuickAction(
                      icon: Icons.checklist_rounded,
                      label: 'My Tasks',
                      color: const Color(0xFF6A1B9A),
                      onTap: () => outerContext
                          .findAncestorStateOfType<_LeaderHomeState>()
                          ?._tabController
                          .animateTo(1),
                    ),
                    const SizedBox(width: 8),
                    _QuickAction(
                      icon: Icons.arrow_upward_rounded,
                      label: 'Escalations',
                      color: const Color(0xFFD84315),
                      onTap: () => Navigator.push(
                        outerContext,
                        MaterialPageRoute(
                            builder: (_) => const EscalationsScreen()),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _OverviewStat extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;
  final Color color;

  const _OverviewStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 6),
          Text(
            '$value',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Status Badge Widget ────────────────────────────────────────────────────
class StatusBadge extends StatelessWidget {
  final ReportModel report;

  const StatusBadge({super.key, required this.report});

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return AppColors.warning;
      case 'in-progress':
        return Colors.blue;
      case 'escalated':
        return Colors.orange;
      case 'resolved':
        return AppColors.success;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _getStatusColor(report.status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        report.status.replaceAll('-', ' ').toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

// ── Track Village Reports Banner ─────────────────────────────────────────────
class _TrackReportsBanner extends StatelessWidget {
  final ReportService reportService;
  final dynamic user;

  const _TrackReportsBanner({
    required this.reportService,
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ReportModel>>(
      stream: reportService.getLeaderReports(
        role: user.role,
        village: user.village ?? '',
        cell: user.cell ?? '',
        sector: user.sector ?? '',
        district: user.district ?? '',
      ),
      builder: (context, snapshot) {
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              homeTabIndex.value = 2;
            },
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 6, 14, 4),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1565C0), Color(0xFF1976D2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1565C0).withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Row(
                children: [
                  Icon(Icons.track_changes_outlined,
                      color: Colors.white, size: 22),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Track Village Reports',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: Colors.white70, size: 20),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
