import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../utils/theme.dart';

// ── Log entry model ───────────────────────────────────────────────────────────

enum _LogType { userRegistered, reportNew, statusChanged, escalated, resolved }

class _LogEntry {
  final _LogType type;
  final String message;
  final String actorRole;
  final DateTime timestamp;

  const _LogEntry({
    required this.type,
    required this.message,
    required this.actorRole,
    required this.timestamp,
  });

  Color get dotColor {
    switch (type) {
      case _LogType.userRegistered:
        return const Color(0xFF2E7D32); // green
      case _LogType.reportNew:
        return const Color(0xFFF57F17); // amber
      case _LogType.statusChanged:
        return const Color(0xFF1565C0); // blue
      case _LogType.escalated:
        return const Color(0xFFD84315); // red
      case _LogType.resolved:
        return const Color(0xFF2E7D32); // green
    }
  }

  IconData get icon {
    switch (type) {
      case _LogType.userRegistered:
        return Icons.person_add_rounded;
      case _LogType.reportNew:
        return Icons.description_outlined;
      case _LogType.statusChanged:
        return Icons.sync_rounded;
      case _LogType.escalated:
        return Icons.arrow_upward_rounded;
      case _LogType.resolved:
        return Icons.task_alt_rounded;
    }
  }
}

// ── Screen ────────────────────────────────────────────────────────────────────

class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  final List<QueryDocumentSnapshot> _reportDocs = [];
  final List<QueryDocumentSnapshot> _userDocs = [];
  StreamSubscription<QuerySnapshot>? _reportSub;
  StreamSubscription<QuerySnapshot>? _userSub;

  String _roleFilter = 'All';
  static const _roleOptions = [
    'All',
    'Admin',
    'Cell Leader',
    'Village Leader',
    'Citizen',
    'System',
  ];

  @override
  void initState() {
    super.initState();
    _reportSub = FirebaseFirestore.instance
        .collection('reports')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .listen((snap) {
      if (mounted) {
        setState(() {
          _reportDocs
            ..clear()
            ..addAll(snap.docs);
        });
      }
    });

    _userSub = FirebaseFirestore.instance
        .collection('users')
        .orderBy('createdAt', descending: true)
        .limit(60)
        .snapshots()
        .listen((snap) {
      if (mounted) {
        setState(() {
          _userDocs
            ..clear()
            ..addAll(snap.docs);
        });
      }
    });
  }

  @override
  void dispose() {
    _reportSub?.cancel();
    _userSub?.cancel();
    super.dispose();
  }

  // ── Build sorted timeline entries ─────────────────────────────────────────

  List<_LogEntry> _buildEntries() {
    final entries = <_LogEntry>[];

    for (final doc in _reportDocs) {
      final data = doc.data() as Map<String, dynamic>;
      final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
      if (createdAt == null) continue;

      final citizenName = (data['citizenName'] as String?) ?? 'Unknown';
      final shortId =
          doc.id.length >= 6 ? doc.id.substring(0, 6).toUpperCase() : doc.id;
      final category = (data['category'] as String?) ?? 'unknown';
      final status = (data['status'] as String?) ?? 'pending';

      // New report submitted
      entries.add(_LogEntry(
        type: _LogType.reportNew,
        message: '$citizenName submitted report #$shortId ($category)',
        actorRole: 'Citizen',
        timestamp: createdAt,
      ));

      // Escalation history entries
      final history = (data['escalationHistory'] as List?) ?? [];
      for (final esc in history) {
        if (esc is! Map) continue;
        final escTs = (esc['escalatedAt'] as Timestamp?)?.toDate();
        if (escTs == null) continue;
        final from = (esc['fromLevel'] as String?) ?? '?';
        final to = (esc['toLevel'] as String?) ?? '?';
        entries.add(_LogEntry(
          type: _LogType.escalated,
          message: 'Report #$shortId escalated from $from to $to level',
          actorRole: 'System',
          timestamp: escTs,
        ));
      }

      // Resolved entry
      if (status == 'resolved') {
        final resolvedAt = (data['resolvedAt'] as Timestamp?)?.toDate();
        if (resolvedAt != null) {
          entries.add(_LogEntry(
            type: _LogType.resolved,
            message: 'Report #$shortId marked as Resolved',
            actorRole: 'Leader',
            timestamp: resolvedAt,
          ));
        }
      }
    }

    for (final doc in _userDocs) {
      final data = doc.data() as Map<String, dynamic>;
      final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
      if (createdAt == null) continue;

      final role = (data['role'] as String?) ?? 'citizen';
      final name = (data['fullName'] as String?) ?? 'Unknown';
      final roleLabel = _formatRole(role);

      entries.add(_LogEntry(
        type: _LogType.userRegistered,
        message: '$roleLabel $name registered in the system',
        actorRole: roleLabel,
        timestamp: createdAt,
      ));
    }

    // Sort newest-first
    entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // Apply role filter
    if (_roleFilter != 'All') {
      return entries
          .where((e) =>
              e.actorRole.toLowerCase().contains(_roleFilter.toLowerCase()))
          .toList();
    }

    return entries;
  }

  String _formatRole(String role) {
    switch (role) {
      case 'cell_leader':
        return 'Cell Leader';
      case 'village_leader':
        return 'Village Leader';
      case 'admin':
        return 'Admin';
      case 'citizen':
        return 'Citizen';
      default:
        return role;
    }
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} min ago';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours} hr${diff.inHours > 1 ? 's' : ''} ago';
    }
    if (diff.inDays < 7) {
      return '${diff.inDays} day${diff.inDays > 1 ? 's' : ''} ago';
    }
    return DateFormat('d MMM yyyy').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final entries = _buildEntries();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Audit Log')),
      body: Column(
        children: [
          // ── Role filter chips ──────────────────────────────────────────────
          Container(
            color: Colors.white,
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _roleOptions.map((role) {
                  final selected = _roleFilter == role;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(role),
                      selected: selected,
                      onSelected: (_) =>
                          setState(() => _roleFilter = role),
                      selectedColor:
                          AppColors.primary.withValues(alpha: 0.15),
                      checkmarkColor: AppColors.primary,
                      backgroundColor: Colors.white,
                      side: BorderSide(
                        color: selected
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: selected
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const Divider(height: 1),

          // ── Entry count banner ─────────────────────────────────────────────
          if (entries.isNotEmpty)
            Container(
              width: double.infinity,
              color: AppColors.primary.withValues(alpha: 0.04),
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                '${entries.length} activit${entries.length == 1 ? 'y' : 'ies'}',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary),
              ),
            ),

          // ── Timeline ──────────────────────────────────────────────────────
          Expanded(
            child: entries.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.history_rounded,
                            size: 56, color: AppColors.textMuted),
                        SizedBox(height: 12),
                        Text(
                          'No activity recorded yet',
                          style: TextStyle(
                              fontSize: 15,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'System actions will appear here as they happen.',
                          style: TextStyle(
                              fontSize: 13, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: entries.length,
                    itemBuilder: (context, i) {
                      final entry = entries[i];
                      final isLast = i == entries.length - 1;
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ── Left: dot + connector line ─────────────
                            Column(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: entry.dotColor
                                        .withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    entry.icon,
                                    size: 16,
                                    color: entry.dotColor,
                                  ),
                                ),
                                if (!isLast)
                                  Expanded(
                                    child: Container(
                                      width: 1.5,
                                      margin: const EdgeInsets.symmetric(
                                          vertical: 4),
                                      color: AppColors.border,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(width: 12),

                            // ── Right: entry card ──────────────────────
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border:
                                        Border.all(color: AppColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.message,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          // Role badge
                                          Container(
                                            padding:
                                                const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3),
                                            decoration: BoxDecoration(
                                              color: entry.dotColor
                                                  .withValues(alpha: 0.1),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              entry.actorRole,
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: entry.dotColor,
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          const Icon(Icons.access_time_rounded,
                                              size: 12,
                                              color: AppColors.textMuted),
                                          const SizedBox(width: 4),
                                          Text(
                                            _timeAgo(entry.timestamp),
                                            style: const TextStyle(
                                                fontSize: 11,
                                                color: AppColors.textMuted),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
