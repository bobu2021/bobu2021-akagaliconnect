import 'dart:developer' as developer;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationService {
  static final FirebaseMessaging _firebaseMessaging =
      FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const String _reportNotificationsKey = 'settings_report_notifications';
  static const String _escalationAlertsKey = 'settings_escalation_alerts';
  static const String _statusUpdatesKey = 'settings_status_updates';
  static const String _newRegistrationKey = 'settings_new_registration';

  static Map<String, bool> _notificationPreferences = {
    'reportNotifications': true,
    'escalationAlerts': true,
    'statusUpdates': true,
    'newRegistration': true,
  };

  static Future<void> init() async {
    await _loadPreferences();

    // Request notification permission
    await _firebaseMessaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    // Get FCM token
    final token = await _firebaseMessaging.getToken();
    developer.log('FCM Token: $token');

    // Initialize local notifications
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
      requestSoundPermission: true,
      requestBadgePermission: true,
      requestAlertPermission: true,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(initSettings);

    // Handle foreground messages
    setupForegroundHandler();
  }

  static void setupForegroundHandler() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      developer.log('Message received: ${message.notification?.title}');

      if (!_shouldDisplayForegroundNotification(message.data)) {
        developer.log('Notification suppressed by user preferences');
        return;
      }

      if (message.notification != null) {
        _showLocalNotification(
          title: message.notification!.title ?? 'AkagaliConnect',
          body: message.notification!.body ?? '',
          payload: message.data,
        );
      }
    });
  }

  static Future<void> _showLocalNotification({
    required String title,
    required String body,
    Map<String, dynamic>? payload,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'akagaliconnect_channel',
      'AkagaliConnect Notifications',
      channelDescription: 'Notifications from AkagaliConnect',
      importance: Importance.high,
      priority: Priority.high,
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecond,
      title,
      body,
      notificationDetails,
      payload: payload?['reportId'],
    );
  }

  static Stream<String> get tokenStream => _firebaseMessaging.onTokenRefresh;

  static Future<void> updatePreferences(Map<String, bool> preferences) async {
    _notificationPreferences = {
      ..._notificationPreferences,
      ...preferences,
    };

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(
      _reportNotificationsKey,
      _notificationPreferences['reportNotifications'] ?? true,
    );
    await prefs.setBool(
      _escalationAlertsKey,
      _notificationPreferences['escalationAlerts'] ?? true,
    );
    await prefs.setBool(
      _statusUpdatesKey,
      _notificationPreferences['statusUpdates'] ?? true,
    );
    await prefs.setBool(
      _newRegistrationKey,
      _notificationPreferences['newRegistration'] ?? true,
    );
  }

  static Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    _notificationPreferences = {
      'reportNotifications': prefs.getBool(_reportNotificationsKey) ?? true,
      'escalationAlerts': prefs.getBool(_escalationAlertsKey) ?? true,
      'statusUpdates': prefs.getBool(_statusUpdatesKey) ?? true,
      'newRegistration': prefs.getBool(_newRegistrationKey) ?? true,
    };
  }

  static bool _shouldDisplayForegroundNotification(Map<String, dynamic> data) {
    final type = _notificationType(data);
    switch (type) {
      case 'report_created':
        return _notificationPreferences['reportNotifications'] ?? true;
      case 'report_escalated':
        return _notificationPreferences['escalationAlerts'] ?? true;
      case 'status_update':
        return _notificationPreferences['statusUpdates'] ?? true;
      case 'new_registration':
        return _notificationPreferences['newRegistration'] ?? true;
      default:
        return true;
    }
  }

  static String _notificationType(Map<String, dynamic> data) {
    final rawType =
        data['type'] ?? data['notificationType'] ?? data['category'];
    if (rawType is String) {
      return rawType;
    }
    return '';
  }
}
