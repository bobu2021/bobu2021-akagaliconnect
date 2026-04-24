import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/user_model.dart';
import '../../services/app_settings_service.dart';
import '../../utils/app_strings.dart';
import '../../utils/theme.dart';

class AdminNotificationsScreen extends StatefulWidget {
  final UserModel? admin;

  const AdminNotificationsScreen({super.key, required this.admin});

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  // Sample notifications - in a real app, these would come from Firestore
  final List<Map<String, dynamic>> _notifications = [
    {
      'id': 1,
      'title': 'New Report Submitted',
      'message': 'A citizen has submitted a report in Kigali District',
      'timestamp': DateTime.now().subtract(const Duration(hours: 2)),
      'icon': Icons.description_rounded,
      'color': const Color(0xFFE65100),
      'read': false,
    },
    {
      'id': 2,
      'title': 'High Priority Alert',
      'message': '5 pending reports require immediate attention',
      'timestamp': DateTime.now().subtract(const Duration(hours: 4)),
      'icon': Icons.warning_rounded,
      'color': Colors.red,
      'read': false,
    },
    {
      'id': 3,
      'title': 'Task Escalated',
      'message': 'A village leader has escalated a task',
      'timestamp': DateTime.now().subtract(const Duration(days: 1)),
      'icon': Icons.arrow_upward_rounded,
      'color': Colors.orange,
      'read': true,
    },
    {
      'id': 4,
      'title': 'New Cell Leader Registered',
      'message': 'John Doe has been registered as a new Cell Leader',
      'timestamp': DateTime.now().subtract(const Duration(days: 2)),
      'icon': Icons.person_add_rounded,
      'color': AppColors.primary,
      'read': true,
    },
    {
      'id': 5,
      'title': 'System Report Generated',
      'message': 'Monthly analytics report has been generated',
      'timestamp': DateTime.now().subtract(const Duration(days: 3)),
      'icon': Icons.bar_chart_rounded,
      'color': Colors.blue,
      'read': true,
    },
  ];

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsService>();
    final lang = settings.language;
    final visibleNotifications = _notifications.where((notification) {
      final title = notification['title'] as String? ?? '';
      if (title == 'New Report Submitted') {
        return settings.allowsNotificationType('report_created');
      }
      if (title == 'Task Escalated') {
        return settings.allowsNotificationType('report_escalated');
      }
      if (title == 'New Cell Leader Registered') {
        return settings.allowsNotificationType('new_registration');
      }
      return true;
    }).toList();

    final unreadCount = visibleNotifications.where((n) => !n['read']).length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(AppStrings.tr(lang, 'notifications')),
        centerTitle: true,
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: _markAllAsRead,
              child: Text(
                AppStrings.tr(lang, 'markAllAsRead'),
                style: const TextStyle(color: AppColors.primary),
              ),
            ),
        ],
      ),
      body: visibleNotifications.isEmpty
          ? _buildEmptyState()
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: visibleNotifications.length,
              itemBuilder: (context, index) {
                final notification = visibleNotifications[index];
                return _buildNotificationCard(notification);
              },
            ),
    );
  }

  Widget _buildEmptyState() {
    final lang = context.watch<AppSettingsService>().language;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.notifications_none_rounded,
            size: 64,
            color: AppColors.textSecondary.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          Text(
            AppStrings.tr(lang, 'noNotifications'),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppStrings.tr(lang, 'allCaughtUp'),
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationCard(Map<String, dynamic> notification) {
    final language = context.watch<AppSettingsService>().language;
    final isRead = notification['read'] as bool;
    final title = _localizedNotificationTitle(
      notification['title'] as String,
      language,
    );
    final message = _localizedNotificationMessage(
      notification['message'] as String,
      language,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:
            isRead ? Colors.white : AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isRead ? const Color(0xFFE0E0E0) : AppColors.primary,
          width: isRead ? 1 : 1.5,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: (notification['color'] as Color).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              notification['icon'] as IconData,
              color: notification['color'] as Color,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),

          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                          decoration: isRead ? null : TextDecoration.none,
                        ),
                      ),
                    ),
                    if (!isRead)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _formatTime(notification['timestamp'] as DateTime),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFAAAAAA),
                  ),
                ),
              ],
            ),
          ),

          // Action Button
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'delete') {
                setState(() {
                  _notifications.removeWhere(
                    (n) => n['id'] == notification['id'],
                  );
                });
              } else if (value == 'read') {
                setState(() {
                  notification['read'] = !notification['read'];
                });
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'read',
                child: Row(
                  children: [
                    Icon(
                      isRead
                          ? Icons.mark_email_unread_rounded
                          : Icons.mark_email_read_rounded,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isRead
                          ? AppStrings.tr(
                              context.read<AppSettingsService>().language,
                              'markAsUnread',
                            )
                          : AppStrings.tr(
                              context.read<AppSettingsService>().language,
                              'markAsRead',
                            ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    const Icon(Icons.delete_rounded, color: Colors.red),
                    const SizedBox(width: 8),
                    Text(
                      AppStrings.tr(
                        context.read<AppSettingsService>().language,
                        'delete',
                      ),
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _markAllAsRead() {
    setState(() {
      for (var notification in _notifications) {
        notification['read'] = true;
      }
    });
  }

  String _formatTime(DateTime dateTime) {
    final language = context.read<AppSettingsService>().language;
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return AppStrings.tr(language, 'justNow');
    } else if (difference.inHours < 1) {
      return AppStrings.tr(language, 'mAgo',
          params: {'value': '${difference.inMinutes}'});
    } else if (difference.inHours < 24) {
      return AppStrings.tr(language, 'hAgo',
          params: {'value': '${difference.inHours}'});
    } else if (difference.inDays < 7) {
      return AppStrings.tr(language, 'dAgo',
          params: {'value': '${difference.inDays}'});
    } else {
      return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
    }
  }

  String _localizedNotificationTitle(String value, String language) {
    switch (value) {
      case 'New Report Submitted':
        return AppStrings.tr(language, 'newReportSubmitted');
      case 'Task Escalated':
        return AppStrings.tr(language, 'reportEscalated');
      default:
        return value;
    }
  }

  String _localizedNotificationMessage(String value, String language) {
    switch (value) {
      case 'A citizen has submitted a report in Kigali District':
        return AppStrings.tr(
          language,
          'newReportSubmittedDesc',
          params: {'title': 'Kigali District'},
        );
      case 'A village leader has escalated a task':
        return AppStrings.tr(
          language,
          'reportEscalatedDesc',
          params: {'title': 'Task'},
        );
      default:
        return value;
    }
  }
}
