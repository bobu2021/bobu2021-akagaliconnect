import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_model.dart';
import 'notification_service.dart';

class AppSettingsService extends ChangeNotifier {
  static const _reportNotificationsKey = 'settings_report_notifications';
  static const _escalationAlertsKey = 'settings_escalation_alerts';
  static const _statusUpdatesKey = 'settings_status_updates';
  static const _newRegistrationKey = 'settings_new_registration';
  static const _languageKey = 'settings_language';
  static const _themeKey = 'settings_theme';

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _reportNotifications = true;
  bool _escalationAlerts = true;
  bool _statusUpdates = true;
  bool _newRegistration = true;
  String _language = 'english';
  String _theme = 'system';
  bool _isLoaded = false;
  String? _lastUserId;

  bool get isLoaded => _isLoaded;
  bool get reportNotifications => _reportNotifications;
  bool get escalationAlerts => _escalationAlerts;
  bool get statusUpdates => _statusUpdates;
  bool get newRegistration => _newRegistration;
  String get language => _language;
  String get theme => _theme;
  String? get syncedUserId => _lastUserId;

  Map<String, bool> get notificationPreferences => {
        'reportNotifications': _reportNotifications,
        'escalationAlerts': _escalationAlerts,
        'statusUpdates': _statusUpdates,
        'newRegistration': _newRegistration,
      };

  ThemeMode get themeMode {
    switch (_theme) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Locale? get locale {
    switch (_language) {
      case 'kinyarwanda':
        // Flutter's built-in Material localizations do not currently include
        // Kinyarwanda. Keep the user's preference, but safely fall back to
        // English until app-specific rw translations are added.
        return const Locale('en');
      case 'french':
        return const Locale('fr');
      case 'english':
        return const Locale('en');
      default:
        return null;
    }
  }

  AppSettingsService() {
    unawaited(initialize());
  }

  Future<void> initialize() async {
    if (_isLoaded) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    _reportNotifications = prefs.getBool(_reportNotificationsKey) ?? true;
    _escalationAlerts = prefs.getBool(_escalationAlertsKey) ?? true;
    _statusUpdates = prefs.getBool(_statusUpdatesKey) ?? true;
    _newRegistration = prefs.getBool(_newRegistrationKey) ?? true;
    _language = prefs.getString(_languageKey) ?? 'english';
    _theme = prefs.getString(_themeKey) ?? 'system';
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> loadForUser(UserModel? user) async {
    _lastUserId = user?.uid;
    await initialize();

    final userId = user?.uid;
    if (userId == null) {
      await NotificationService.updatePreferences(notificationPreferences);
      return;
    }

    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      final data = doc.data();
      if (data == null) {
        await NotificationService.updatePreferences(notificationPreferences);
        return;
      }

      final appSettings = _readSettingsMap(data);
      final notifications = _readNotificationSettings(appSettings, data);
      final display = _readDisplaySettings(appSettings, data);

      _reportNotifications =
          notifications['reportNotifications'] ?? _reportNotifications;
      _escalationAlerts =
          notifications['escalationAlerts'] ?? _escalationAlerts;
      _statusUpdates = notifications['statusUpdates'] ?? _statusUpdates;
      _newRegistration = notifications['newRegistration'] ?? _newRegistration;
      _language = display['language'] ?? _language;
      _theme = display['theme'] ?? _theme;

      await _persistLocalOnly();
      await NotificationService.updatePreferences(notificationPreferences);
      notifyListeners();
    } catch (_) {
      await NotificationService.updatePreferences(notificationPreferences);
    }
  }

  Future<void> setReportNotifications(bool value, {String? userId}) {
    return _updateNotificationSetting(
      key: 'reportNotifications',
      value: value,
      userId: userId,
    );
  }

  Future<void> setEscalationAlerts(bool value, {String? userId}) {
    return _updateNotificationSetting(
      key: 'escalationAlerts',
      value: value,
      userId: userId,
    );
  }

  Future<void> setStatusUpdates(bool value, {String? userId}) {
    return _updateNotificationSetting(
      key: 'statusUpdates',
      value: value,
      userId: userId,
    );
  }

  Future<void> setNewRegistration(bool value, {String? userId}) {
    return _updateNotificationSetting(
      key: 'newRegistration',
      value: value,
      userId: userId,
    );
  }

  Future<void> setLanguage(String value, {String? userId}) async {
    _language = value;
    await _persistSetting(_languageKey, value);
    await _persistToFirestore(userId, displaySettings: {'language': value});
    notifyListeners();
  }

  Future<void> setTheme(String value, {String? userId}) async {
    _theme = value;
    await _persistSetting(_themeKey, value);
    await _persistToFirestore(userId, displaySettings: {'theme': value});
    notifyListeners();
  }

  Future<void> clearLocalCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_reportNotificationsKey);
    await prefs.remove(_escalationAlertsKey);
    await prefs.remove(_statusUpdatesKey);
    await prefs.remove(_newRegistrationKey);
    await prefs.remove(_languageKey);
    await prefs.remove(_themeKey);

    _reportNotifications = true;
    _escalationAlerts = true;
    _statusUpdates = true;
    _newRegistration = true;
    _language = 'english';
    _theme = 'system';

    await NotificationService.updatePreferences(notificationPreferences);
    notifyListeners();
  }

  Map<String, dynamic> buildExportData(UserModel? user) {
    return {
      'profile': user?.toMap(),
      'notificationPreferences': notificationPreferences,
      'displayPreferences': {
        'language': _language,
        'theme': _theme,
      },
      'exportedAt': DateTime.now().toIso8601String(),
    };
  }

  bool allowsNotificationType(String type) {
    switch (type) {
      case 'report_created':
        return _reportNotifications;
      case 'report_escalated':
        return _escalationAlerts;
      case 'status_update':
        return _statusUpdates;
      case 'new_registration':
        return _newRegistration;
      default:
        return true;
    }
  }

  Map<String, dynamic> _readSettingsMap(Map<String, dynamic> data) {
    final nested = data['appSettings'];
    if (nested is Map<String, dynamic>) {
      return nested;
    }
    final legacy = data['settings'];
    if (legacy is Map<String, dynamic>) {
      return legacy;
    }
    return {};
  }

  Map<String, bool> _readNotificationSettings(
    Map<String, dynamic> appSettings,
    Map<String, dynamic> data,
  ) {
    final source = _extractMap([
      appSettings['notifications'],
      appSettings['notificationPreferences'],
      data['notificationPreferences'],
      data['notificationSettings'],
    ]);

    return {
      'reportNotifications': _readBool(source, 'reportNotifications'),
      'escalationAlerts': _readBool(source, 'escalationAlerts'),
      'statusUpdates': _readBool(source, 'statusUpdates'),
      'newRegistration': _readBool(source, 'newRegistration'),
    };
  }

  Map<String, String> _readDisplaySettings(
    Map<String, dynamic> appSettings,
    Map<String, dynamic> data,
  ) {
    final source = _extractMap([
      appSettings['display'],
      appSettings['displayPreferences'],
      data['displayPreferences'],
      data['displaySettings'],
    ]);

    return {
      'language': _readString(source, 'language') ?? _language,
      'theme': _readString(source, 'theme') ?? _theme,
    };
  }

  Map<String, dynamic> _extractMap(List<dynamic> candidates) {
    for (final candidate in candidates) {
      if (candidate is Map<String, dynamic>) {
        return candidate;
      }
    }
    return {};
  }

  bool _readBool(Map<String, dynamic> source, String key) {
    final value = source[key];
    if (value is bool) {
      return value;
    }
    if (value is String) {
      return value.toLowerCase() == 'true';
    }
    return notificationPreferences[key] ?? true;
  }

  String? _readString(Map<String, dynamic> source, String key) {
    final value = source[key];
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    return null;
  }

  Future<void> _updateNotificationSetting({
    required String key,
    required bool value,
    String? userId,
  }) async {
    switch (key) {
      case 'reportNotifications':
        _reportNotifications = value;
        break;
      case 'escalationAlerts':
        _escalationAlerts = value;
        break;
      case 'statusUpdates':
        _statusUpdates = value;
        break;
      case 'newRegistration':
        _newRegistration = value;
        break;
    }

    await _persistSetting(_prefKeyFor(key), value);
    await _persistToFirestore(userId, notificationSettings: {key: value});
    await NotificationService.updatePreferences(notificationPreferences);
    notifyListeners();
  }

  String _prefKeyFor(String key) {
    return switch (key) {
      'reportNotifications' => _reportNotificationsKey,
      'escalationAlerts' => _escalationAlertsKey,
      'statusUpdates' => _statusUpdatesKey,
      'newRegistration' => _newRegistrationKey,
      _ => _reportNotificationsKey,
    };
  }

  Future<void> _persistSetting(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) {
      await prefs.setBool(key, value);
    } else if (value is String) {
      await prefs.setString(key, value);
    }
  }

  Future<void> _persistLocalOnly() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_reportNotificationsKey, _reportNotifications);
    await prefs.setBool(_escalationAlertsKey, _escalationAlerts);
    await prefs.setBool(_statusUpdatesKey, _statusUpdates);
    await prefs.setBool(_newRegistrationKey, _newRegistration);
    await prefs.setString(_languageKey, _language);
    await prefs.setString(_themeKey, _theme);
  }

  Future<void> _persistToFirestore(
    String? userId, {
    Map<String, dynamic>? notificationSettings,
    Map<String, dynamic>? displaySettings,
  }) async {
    final targetUserId = userId ?? _lastUserId;
    if (targetUserId == null) {
      return;
    }

    final data = <String, dynamic>{
      if (notificationSettings != null)
        'notificationPreferences': notificationSettings,
      if (displaySettings != null) 'displayPreferences': displaySettings,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _firestore.collection('users').doc(targetUserId).set(
      {'appSettings': data},
      SetOptions(merge: true),
    );
  }
}
