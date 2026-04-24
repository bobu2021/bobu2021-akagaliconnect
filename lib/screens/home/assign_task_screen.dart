import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/task_model.dart';
import '../../services/auth_service.dart';
import '../../utils/constants.dart';
import '../../utils/theme.dart';

class AssignTaskScreen extends StatefulWidget {
  const AssignTaskScreen({super.key});

  @override
  State<AssignTaskScreen> createState() => _AssignTaskScreenState();
}

class _AssignTaskScreenState extends State<AssignTaskScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionCtrl = TextEditingController();

  String? _selectedTaskType;
  String? _selectedLeaderId;
  String? _selectedLeaderName;
  List<Map<String, dynamic>> _leaders = [];

  bool _isLoading = false;
  bool _isLoadingLeaders = true;
  String? _errorMessage;
  DateTime? _dueDate;

  @override
  void initState() {
    super.initState();
    _loadLeaders();
  }

  @override
  void dispose() {
    _descriptionCtrl.dispose();
    super.dispose();
  }

  /// Load village leaders — try by cell first, then sector, then all
  Future<void> _loadLeaders() async {
    setState(() => _isLoadingLeaders = true);
    try {
      final currentUser = context.read<AuthService>().currentUser;
      if (currentUser == null || !currentUser.isCellLeader) {
        setState(() {
          _leaders = [];
          _isLoadingLeaders = false;
        });
        return;
      }

      QuerySnapshot? snap;

      // 1. Try by cell
      if (currentUser.cell != null && currentUser.cell!.isNotEmpty) {
        snap = await FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'village_leader')
            .where('cell', isEqualTo: currentUser.cell)
            .get();
      }

      // 2. Fall back to sector
      if ((snap == null || snap.docs.isEmpty) &&
          currentUser.sector != null &&
          currentUser.sector!.isNotEmpty) {
        snap = await FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'village_leader')
            .where('sector', isEqualTo: currentUser.sector)
            .get();
      }

      // 3. Last resort — all village leaders
      if (snap == null || snap.docs.isEmpty) {
        snap = await FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'village_leader')
            .get();
      }

      setState(() {
        _leaders = snap!.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return {
            'id': doc.id,
            'name': data['fullName'] ?? 'Unknown',
            'village': data['village'] ?? '',
            'cell': data['cell'] ?? '',
            'phone': data['phone'] ?? '',
          };
        }).toList();
        _isLoadingLeaders = false;
      });
    } catch (e) {
      debugPrint('Error loading leaders: $e');
      setState(() => _isLoadingLeaders = false);
    }
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now().add(const Duration(days: 3)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _assignTask() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedLeaderId == null) {
      setState(() => _errorMessage = 'Please select a village leader');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final currentUser = context.read<AuthService>().currentUser;
      if (currentUser == null) {
        setState(() => _errorMessage = 'User not logged in');
        return;
      }

      final taskTitle = _selectedTaskType!;

      final task = TaskModel(
        id: '',
        title: taskTitle,
        description: _descriptionCtrl.text.trim(),
        assignedBy: currentUser.uid,
        assignedByName: currentUser.fullName,
        assignedTo: _selectedLeaderId!,
        assignedToName: _selectedLeaderName ?? '',
        status: 'pending',
        createdAt: DateTime.now(),
        dueDate: _dueDate,
        district: currentUser.district ?? '',
        sector: currentUser.sector ?? '',
        cell: currentUser.cell ?? '',
        village: currentUser.village,
      );

      // Save task
      await FirebaseFirestore.instance
          .collection('tasks')
          .add(task.toFirestore());

      // In-app notification for assignee
      await FirebaseFirestore.instance.collection('notifications').add({
        'type': 'task_assigned',
        'recipientId': _selectedLeaderId,
        'title': 'New Task Assigned',
        'body': '"$taskTitle" assigned by ${currentUser.fullName}',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('Task assigned to $_selectedLeaderName successfully!'),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 2),
          ),
        );
        await Future.delayed(const Duration(milliseconds: 400));
        if (mounted) Navigator.of(context).pop();
      }
    } catch (e) {
      setState(() => _errorMessage = 'Error assigning task: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthService>().currentUser;

    if (currentUser == null || !currentUser.isCellLeader) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Assign Task')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline, size: 60, color: AppColors.textMuted),
                SizedBox(height: 16),
                Text('Cell Leaders Only',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary)),
                SizedBox(height: 8),
                Text(
                  'Only cell leaders can assign tasks to village leaders.',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Assign Task')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Error banner
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error, color: Colors.red, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(_errorMessage!,
                          style: const TextStyle(
                              color: Colors.red, fontSize: 13)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // ── Task Type Dropdown ────────────────────────────────────────
            const _FieldLabel('Task Type *'),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _selectedTaskType,
              isExpanded: true,
              decoration: _inputDeco('Select task type'),
              items: kTaskTypes
                  .map((type) => DropdownMenuItem(
                        value: type,
                        child: Text(type,
                            style: const TextStyle(fontSize: 14)),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _selectedTaskType = v),
              validator: (v) =>
                  v == null ? 'Please select a task type' : null,
            ),
            const SizedBox(height: 18),

            // ── Description ───────────────────────────────────────────────
            const _FieldLabel('Task Description *'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _descriptionCtrl,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: _inputDeco('Describe what needs to be done…'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Description required'
                  : null,
            ),
            const SizedBox(height: 18),

            // ── Due Date ─────────────────────────────────────────────────
            const _FieldLabel('Due Date (optional)'),
            const SizedBox(height: 8),
            InkWell(
              onTap: _pickDueDate,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 13),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                      color: _dueDate != null
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _dueDate == null
                            ? 'Select a due date'
                            : '${_dueDate!.day} / ${_dueDate!.month} / ${_dueDate!.year}',
                        style: TextStyle(
                          fontSize: 14,
                          color: _dueDate == null
                              ? AppColors.textMuted
                              : AppColors.textPrimary,
                          fontWeight: _dueDate != null
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                    if (_dueDate != null)
                      GestureDetector(
                        onTap: () => setState(() => _dueDate = null),
                        child: const Icon(Icons.close,
                            size: 16, color: AppColors.textMuted),
                      )
                    else
                      const Icon(Icons.chevron_right,
                          size: 18, color: AppColors.textMuted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),

            // ── Village Leader Selection ──────────────────────────────────
            const _FieldLabel('Assign To *'),
            const SizedBox(height: 10),
            if (_isLoadingLeaders)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_leaders.isEmpty)
              _NoLeadersWidget(onRetry: _loadLeaders)
            else
              Column(
                children: _leaders.map((leader) {
                  final isSelected = _selectedLeaderId == leader['id'];
                  return GestureDetector(
                    onTap: () => setState(() {
                      _selectedLeaderId = leader['id'] as String;
                      _selectedLeaderName = leader['name'] as String;
                      _errorMessage = null;
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary.withValues(alpha: 0.07)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.border,
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          // Avatar
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.primary
                                      .withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                _initials(leader['name'] as String),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Name + location
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  leader['name'] as String,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    if ((leader['village'] as String)
                                        .isNotEmpty) ...[
                                      const Icon(
                                          Icons.location_on_outlined,
                                          size: 12,
                                          color: AppColors.textSecondary),
                                      const SizedBox(width: 3),
                                      Text(
                                        leader['village'] as String,
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary),
                                      ),
                                    ],
                                    if ((leader['cell'] as String)
                                            .isNotEmpty &&
                                        (leader['village'] as String)
                                            .isNotEmpty)
                                      const Text(' · ',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textMuted)),
                                    if ((leader['cell'] as String)
                                        .isNotEmpty)
                                      Text(
                                        'Cell: ${leader['cell']}',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          // Selection indicator
                          if (isSelected)
                            const Icon(Icons.check_circle_rounded,
                                color: AppColors.primary, size: 22)
                          else
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: AppColors.border),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),

            const SizedBox(height: 28),

            // ── Submit Button ─────────────────────────────────────────────
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed:
                    (_isLoading || _isLoadingLeaders || _leaders.isEmpty)
                        ? null
                        : _assignTask,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1565C0),
                  disabledBackgroundColor: AppColors.border,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.assignment_ind_rounded,
                              color: Colors.white, size: 18),
                          SizedBox(width: 8),
                          Text('Assign Task',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDeco(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide:
                const BorderSide(color: AppColors.primary, width: 1.5)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      );

  String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return (parts[0][0] + parts[1][0]).toUpperCase();
    return parts.isNotEmpty && parts[0].isNotEmpty
        ? parts[0][0].toUpperCase()
        : '?';
  }
}

// ── No leaders widget ─────────────────────────────────────────────────────────
class _NoLeadersWidget extends StatelessWidget {
  final VoidCallback onRetry;
  const _NoLeadersWidget({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.info_outline, color: AppColors.warning, size: 18),
              SizedBox(width: 8),
              Text('No village leaders found',
                  style: TextStyle(
                      color: AppColors.warning,
                      fontWeight: FontWeight.w600,
                      fontSize: 13)),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'No village leaders are registered in your cell yet. Ask an admin to register them first.',
            style: TextStyle(color: AppColors.warning, fontSize: 12),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: onRetry,
            child: const Text('Tap to retry',
                style: TextStyle(
                    color: AppColors.warning,
                    fontSize: 12,
                    decoration: TextDecoration.underline)),
          ),
        ],
      ),
    );
  }
}

// ── Field label ───────────────────────────────────────────────────────────────
class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      );
}
