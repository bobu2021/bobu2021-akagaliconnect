import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/user_model.dart';
import '../../services/app_settings_service.dart';
import '../../services/auth_service.dart';
import '../../utils/app_strings.dart';
import '../../utils/theme.dart';

class LeaderNotificationsScreen extends StatelessWidget {
  const LeaderNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    final settings = context.watch<AppSettingsService>();
    final lang = settings.language;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(AppStrings.tr(lang, 'notifications')),
        actions: [
          TextButton(
            onPressed: () => _markAllRead(user.uid),
            child: Text(AppStrings.tr(lang, 'markAllRead'),
                style: const TextStyle(color: Colors.white, fontSize: 12)),
          ),
        ],
      ),
      body: _NotificationsList(user: user),
    );
  }

  Future<void> _markAllRead(String uid) async {
    final snap = await FirebaseFirestore.instance
        .collection('notifications')
        .where('recipientId', isEqualTo: uid)
        .where('read', isEqualTo: false)
        .get();
    final batch = FirebaseFirestore.instance.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'read': true});
    }
    await batch.commit();
  }
}

class _NotificationsList extends StatelessWidget {
  final UserModel user;

  const _NotificationsList({required this.user});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsService>();
    final lang = settings.language;

    // Stream dedicated notifications (task assignments, etc.)
    final notifStream = FirebaseFirestore.instance
        .collection('notifications')
        .where('recipientId', isEqualTo: user.uid)
        .orderBy('createdAt', descending: true)
        .limit(40)
        .snapshots();

    // Stream recent reports in the leader's area
    Query reportsQuery = FirebaseFirestore.instance
        .collection('reports')
        .orderBy('createdAt', descending: true)
        .limit(20);

    if (user.isCellLeader && user.cell != null) {
      reportsQuery = FirebaseFirestore.instance
          .collection('reports')
          .where('cell', isEqualTo: user.cell)
          .orderBy('createdAt', descending: true)
          .limit(20);
    } else if (user.isVillageLeader && user.village != null) {
      reportsQuery = FirebaseFirestore.instance
          .collection('reports')
          .where('village', isEqualTo: user.village)
          .orderBy('createdAt', descending: true)
          .limit(20);
    }

    return StreamBuilder<QuerySnapshot>(
      stream: notifStream,
      builder: (context, notifSnap) {
        return StreamBuilder<QuerySnapshot>(
          stream: reportsQuery.snapshots(),
          builder: (context, reportSnap) {
            if (notifSnap.connectionState == ConnectionState.waiting &&
                reportSnap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final items = <_NotifItem>[];

            // Dedicated notifications (task assignments etc.)
            for (final doc in notifSnap.data?.docs ?? []) {
              final data = doc.data() as Map<String, dynamic>;
              final type = data['type'] as String? ?? '';
              if (type == 'new_registration' &&
                  !settings.allowsNotificationType('new_registration')) {
                continue;
              }
              final title = data['title'] as String? ?? 'Notification';
              final body = data['body'] as String? ?? '';
              final read = data['read'] as bool? ?? false;
              final createdAt = (data['createdAt'] as Timestamp?)?.toDate() ??
                  DateTime.fromMillisecondsSinceEpoch(0);

              IconData icon;
              Color color;
              if (type == 'task_assigned') {
                icon = Icons.assignment_ind_rounded;
                color = const Color(0xFF6A1B9A);
              } else {
                icon = Icons.notifications_rounded;
                color = AppColors.primary;
              }

              items.add(_NotifItem(
                docId: doc.id,
                icon: icon,
                color: color,
                title: title,
                subtitle: body,
                time: createdAt,
                isRead: read,
                canMarkRead: true,
              ));
            }

            // Report-based notifications
            for (final doc in reportSnap.data?.docs ?? []) {
              final data = doc.data() as Map<String, dynamic>;
              final status = data['status'] as String? ?? 'pending';
              final notificationType = status == 'escalated'
                  ? 'report_escalated'
                  : status == 'resolved'
                      ? 'status_update'
                      : 'report_created';
              if (!settings.allowsNotificationType(notificationType)) {
                continue;
              }
              final title = (data['title'] as String? ?? '').isNotEmpty
                  ? data['title'] as String
                  : data['category'] as String? ?? 'Report';
              final createdAt = (data['createdAt'] as Timestamp?)?.toDate() ??
                  DateTime.fromMillisecondsSinceEpoch(0);

              IconData icon;
              Color color;
              String notifTitle;
              String subtitle;

              if (status == 'escalated') {
                icon = Icons.arrow_upward_rounded;
                color = Colors.orange.shade700;
                notifTitle = AppStrings.tr(lang, 'reportEscalated');
                subtitle = AppStrings.tr(
                  lang,
                  'reportEscalatedDesc',
                  params: {'title': title},
                );
              } else if (status == 'resolved') {
                icon = Icons.check_circle_rounded;
                color = AppColors.success;
                notifTitle = AppStrings.tr(lang, 'reportResolved');
                subtitle = AppStrings.tr(
                  lang,
                  'reportResolvedDesc',
                  params: {'title': title},
                );
              } else {
                icon = Icons.description_rounded;
                color = const Color(0xFF1565C0);
                notifTitle = AppStrings.tr(lang, 'newReportSubmitted');
                subtitle = AppStrings.tr(
                  lang,
                  'newReportSubmittedDesc',
                  params: {'title': title},
                );
              }

              items.add(_NotifItem(
                docId: null,
                icon: icon,
                color: color,
                title: notifTitle,
                subtitle: subtitle,
                time: createdAt,
                isRead: status == 'resolved',
                canMarkRead: false,
              ));
            }

            // Sort all by time
            items.sort((a, b) => b.time.compareTo(a.time));

            if (items.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.notifications_none_rounded,
                          size: 40,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        AppStrings.tr(lang, 'noNotificationsYet'),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppStrings.tr(lang, 'notificationsEmptyHint'),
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

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) => _NotifCard(item: items[i]),
            );
          },
        );
      },
    );
  }
}

// ── Data class ───────────────────────────────────────────────────────────────
class _NotifItem {
  final String? docId;
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final DateTime time;
  final bool isRead;
  final bool canMarkRead;

  const _NotifItem({
    required this.docId,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.time,
    required this.isRead,
    required this.canMarkRead,
  });
}

// ── Notification Card ────────────────────────────────────────────────────────
class _NotifCard extends StatelessWidget {
  final _NotifItem item;

  const _NotifCard({required this.item});

  String _timeAgo(DateTime dt, String language) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return AppStrings.tr(language, 'justNow');
    if (diff.inMinutes < 60) {
      return AppStrings.tr(language, 'mAgo',
          params: {'value': '${diff.inMinutes}'});
    }
    if (diff.inHours < 24) {
      return AppStrings.tr(language, 'hAgo',
          params: {'value': '${diff.inHours}'});
    }
    if (diff.inDays < 7) {
      return AppStrings.tr(language, 'dAgo',
          params: {'value': '${diff.inDays}'});
    }
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  Future<void> _markRead() async {
    if (item.docId == null) return;
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(item.docId)
        .update({'read': true});
  }

  @override
  Widget build(BuildContext context) {
    final language = context.watch<AppSettingsService>().language;

    return Container(
      decoration: BoxDecoration(
        color: item.isRead ? Colors.grey.shade50 : item.color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.isRead
              ? AppColors.border
              : item.color.withValues(alpha: 0.3),
          width: item.isRead ? 1 : 1.5,
        ),
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: item.color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(21),
            ),
            child: Icon(item.icon, color: item.color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (!item.isRead)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: item.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  item.subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      _timeAgo(item.time, language),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const Spacer(),
                    if (item.canMarkRead && !item.isRead)
                      GestureDetector(
                        onTap: _markRead,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: item.color.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            AppStrings.tr(language, 'dismiss'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: item.color,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
