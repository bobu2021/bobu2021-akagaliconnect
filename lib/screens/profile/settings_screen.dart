import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/user_model.dart';
import '../../services/app_settings_service.dart';
import '../../services/auth_service.dart';
import '../../utils/app_strings.dart';
import '../../utils/theme.dart';
import 'about_screen.dart';
import 'help_support_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    final settings = context.watch<AppSettingsService>();
    final lang = settings.language;
    String t(String key, {Map<String, String>? params}) =>
        AppStrings.tr(lang, key, params: params);

    if (!settings.isLoaded) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(title: Text(t('settings'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(t('settings')),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // ── Notifications ──────────────────────────────────────────────
            _SettingSection(
              title: t('notifications'),
              icon: Icons.notifications_outlined,
              children: [
                _ToggleSetting(
                  label: t('reportNotifications'),
                  subtitle: t('reportNotificationsDesc'),
                  value: settings.reportNotifications,
                  onChanged: (v) => _saveNotificationSetting(
                    context,
                    settings,
                    user,
                    type: 'reportNotifications',
                    value: v,
                  ),
                ),
                _ToggleSetting(
                  label: t('escalationAlerts'),
                  subtitle: t('escalationAlertsDesc'),
                  value: settings.escalationAlerts,
                  onChanged: (v) => _saveNotificationSetting(
                    context,
                    settings,
                    user,
                    type: 'escalationAlerts',
                    value: v,
                  ),
                ),
                _ToggleSetting(
                  label: t('statusUpdates'),
                  subtitle: t('statusUpdatesDesc'),
                  value: settings.statusUpdates,
                  onChanged: (v) => _saveNotificationSetting(
                    context,
                    settings,
                    user,
                    type: 'statusUpdates',
                    value: v,
                  ),
                ),
                _ToggleSetting(
                  label: t('newRegistrationConfirmation'),
                  subtitle: t('newRegistrationConfirmationDesc'),
                  value: settings.newRegistration,
                  onChanged: (v) => _saveNotificationSetting(
                    context,
                    settings,
                    user,
                    type: 'newRegistration',
                    value: v,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // ── Display & Language ──────────────────────────────────────────
            _SettingSection(
              title: t('displayAndLanguage'),
              icon: Icons.palette_outlined,
              children: [
                _DropdownSetting(
                  label: t('language'),
                  value: settings.language,
                  options: AppStrings.languageOptions(lang),
                  onChanged: (v) => _saveLanguage(context, settings, user, v),
                ),
                _DropdownSetting(
                  label: t('theme'),
                  value: settings.theme,
                  options: AppStrings.themeOptions(lang),
                  onChanged: (v) => _saveTheme(context, settings, user, v),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // ── Account ──────────────────────────────────────────────────────
            _SettingSection(
              title: t('account'),
              icon: Icons.account_circle_outlined,
              children: [
                _ActionSetting(
                  label: t('changePassword'),
                  icon: Icons.lock_outline,
                  onTap: () => _showChangePasswordDialog(context, lang),
                ),
                _ActionSetting(
                  label: t('updatePhoneNumber'),
                  icon: Icons.phone_outlined,
                  onTap: () => _showUpdatePhoneDialog(context, user, lang),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // ── Data ─────────────────────────────────────────────────────────
            _SettingSection(
              title: t('data'),
              icon: Icons.backup_outlined,
              children: [
                _ActionSetting(
                  label: t('clearLocalCache'),
                  icon: Icons.delete_outline,
                  color: Colors.orange,
                  onTap: () => _showClearCacheDialog(context, lang),
                ),
                _ActionSetting(
                  label: t('downloadMyData'),
                  icon: Icons.download_outlined,
                  onTap: () =>
                      _showDownloadDataDialog(context, user, settings, lang),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // ── Support ──────────────────────────────────────────────────────
            _SettingSection(
              title: t('support'),
              icon: Icons.help_outline,
              children: [
                _ActionSetting(
                  label: t('helpAndSupport'),
                  icon: Icons.support_agent_outlined,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const HelpSupportScreen()),
                  ),
                ),
                _ActionSetting(
                  label: t('about'),
                  icon: Icons.info_outline,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AboutScreen()),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // ── Logout ───────────────────────────────────────────────────────
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _showLogoutConfirm(context, lang),
                icon: const Icon(Icons.logout),
                label: Text(t('signOut')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade600,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Future<void> _saveNotificationSetting(
    BuildContext context,
    AppSettingsService settings,
    UserModel? user, {
    required String type,
    required bool value,
  }) async {
    final userId = user?.uid;
    switch (type) {
      case 'reportNotifications':
        await settings.setReportNotifications(value, userId: userId);
        break;
      case 'escalationAlerts':
        await settings.setEscalationAlerts(value, userId: userId);
        break;
      case 'statusUpdates':
        await settings.setStatusUpdates(value, userId: userId);
        break;
      case 'newRegistration':
        await settings.setNewRegistration(value, userId: userId);
        break;
    }

    if (!context.mounted) {
      return;
    }
    final lang = settings.language;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.tr(
            lang,
            'savedSetting',
            params: {'value': AppStrings.tr(lang, type)},
          ),
        ),
      ),
    );
  }

  Future<void> _saveLanguage(
    BuildContext context,
    AppSettingsService settings,
    UserModel? user,
    String value,
  ) async {
    await settings.setLanguage(value, userId: user?.uid);
    if (!context.mounted) {
      return;
    }
    final lang = settings.language;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.tr(
            lang,
            'languageSetTo',
            params: {'value': AppStrings.tr(lang, value)},
          ),
        ),
      ),
    );
  }

  Future<void> _saveTheme(
    BuildContext context,
    AppSettingsService settings,
    UserModel? user,
    String value,
  ) async {
    await settings.setTheme(value, userId: user?.uid);
    if (!context.mounted) {
      return;
    }
    final lang = settings.language;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.tr(
            lang,
            'themeSetTo',
            params: {'value': AppStrings.tr(lang, value)},
          ),
        ),
      ),
    );
  }

  void _showChangePasswordDialog(BuildContext context, String language) {
    final oldPwdCtrl = TextEditingController();
    final newPwdCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.tr(language, 'changePasswordTitle')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: oldPwdCtrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: AppStrings.tr(language, 'currentPassword'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newPwdCtrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: AppStrings.tr(language, 'newPassword'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: confirmCtrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: AppStrings.tr(language, 'confirmPassword'),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.tr(language, 'cancel')),
          ),
          ElevatedButton(
            onPressed: () async {
              if (newPwdCtrl.text != confirmCtrl.text) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content:
                        Text(AppStrings.tr(language, 'passwordsDoNotMatch')),
                  ),
                );
                return;
              }
              final error = await ctx.read<AuthService>().changePassword(
                    currentPassword: oldPwdCtrl.text,
                    newPassword: newPwdCtrl.text,
                  );
              if (!ctx.mounted) {
                return;
              }
              if (error != null) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text(error)),
                );
                return;
              }
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(
                  content: Text(
                      AppStrings.tr(language, 'passwordChangedSuccessfully')),
                ),
              );
              Navigator.pop(ctx);
            },
            child: Text(AppStrings.tr(language, 'change')),
          ),
        ],
      ),
    );
  }

  void _showUpdatePhoneDialog(
      BuildContext context, dynamic user, String language) {
    final phoneCtrl = TextEditingController(text: user?.phone ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.tr(language, 'updatePhoneNumberTitle')),
        content: TextField(
          controller: phoneCtrl,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: AppStrings.tr(language, 'phoneNumber'),
            hintText: AppStrings.tr(language, 'phoneNumberHint'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.tr(language, 'cancel')),
          ),
          ElevatedButton(
            onPressed: () async {
              final error = await ctx
                  .read<AuthService>()
                  .updatePhoneNumber(phoneCtrl.text.trim());
              if (!ctx.mounted) {
                return;
              }
              if (error != null) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text(error)),
                );
                return;
              }
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(
                  content: Text(AppStrings.tr(language, 'phoneNumberUpdated')),
                ),
              );
              Navigator.pop(ctx);
            },
            child: Text(AppStrings.tr(language, 'update')),
          ),
        ],
      ),
    );
  }

  void _showClearCacheDialog(BuildContext context, String language) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.tr(language, 'clearLocalCacheTitle')),
        content: Text(AppStrings.tr(language, 'clearLocalCacheDesc')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.tr(language, 'cancel')),
          ),
          ElevatedButton(
            onPressed: () async {
              await ctx.read<AppSettingsService>().clearLocalCache();
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(
                    content: Text(AppStrings.tr(language, 'cacheCleared'))),
              );
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
            ),
            child: Text(AppStrings.tr(language, 'clear')),
          ),
        ],
      ),
    );
  }

  Future<void> _showDownloadDataDialog(
    BuildContext context,
    UserModel? user,
    AppSettingsService settings,
    String language,
  ) async {
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppStrings.tr(language, 'pleaseSignInToExport'))),
      );
      return;
    }

    final exportData = settings.buildExportData(user);
    final prettyJson = const JsonEncoder.withIndent('  ').convert(exportData);

    if (!context.mounted) {
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.tr(language, 'downloadMyDataTitle')),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(prettyJson),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.tr(language, 'close')),
          ),
          ElevatedButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: prettyJson));
              if (!ctx.mounted) {
                return;
              }
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(
                  content:
                      Text(AppStrings.tr(language, 'dataCopiedToClipboard')),
                ),
              );
              Navigator.pop(ctx);
            },
            child: Text(AppStrings.tr(language, 'copyJson')),
          ),
        ],
      ),
    );
  }

  void _showLogoutConfirm(BuildContext context, String language) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.tr(language, 'signOutTitle')),
        content: Text(AppStrings.tr(language, 'signOutConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.tr(language, 'cancel')),
          ),
          ElevatedButton(
            onPressed: () {
              context.read<AuthService>().logout();
              Navigator.of(context).pushReplacementNamed('/');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
            ),
            child: Text(AppStrings.tr(language, 'signOut')),
          ),
        ],
      ),
    );
  }
}

// ── Small widgets ───────────────────────────────────────────────────────────

class _SettingSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _SettingSection({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.04),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
              ),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: AppColors.primary),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

class _ToggleSetting extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleSetting({
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.border.withValues(alpha: 0.5)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Transform.scale(
            scale: 0.8,
            child: Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DropdownSetting extends StatelessWidget {
  final String label;
  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  const _DropdownSetting({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.border.withValues(alpha: 0.5)),
        ),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const Spacer(),
          DropdownButton<String>(
            value: value,
            items: options.entries
                .map((e) => DropdownMenuItem(
                      value: e.key,
                      child: Text(e.value),
                    ))
                .toList(),
            onChanged: (v) => onChanged(v ?? value),
            underline: const SizedBox(),
          ),
        ],
      ),
    );
  }
}

class _ActionSetting extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color color;

  const _ActionSetting({
    required this.label,
    required this.icon,
    required this.onTap,
    this.color = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: AppColors.border.withValues(alpha: 0.5)),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
