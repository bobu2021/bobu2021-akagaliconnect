import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'screens/admin/admin_dashboard.dart';
import 'screens/home_screen.dart';
import 'screens/splash_screen.dart';
import 'services/app_settings_service.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'services/report_service.dart';
import 'utils/theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    debugPrint('🚀 Initializing Firebase...');
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('✅ Firebase initialized');

    try {
      await NotificationService.init();
    } catch (e) {
      debugPrint('Notification init error (non-critical): $e');
    }

    // Seed the default admin account once (no-op if already exists)
    debugPrint('🔐 Starting admin seeding...');
    await _seedAdminAccount();
    debugPrint('✅ Admin seeding complete');
  } catch (e) {
    debugPrint('❌ Firebase init error: $e');
  }

  debugPrint('🎬 Launching app...');
  runApp(const AkagaliConnectApp());
}

/// Creates the default system admin account on first launch.
/// Simplified approach: always try to create, handle existing gracefully.
Future<void> _seedAdminAccount() async {
  const adminEmail = 'admin@akagaliconnect.rw';
  const adminPassword = '123456'; // Super simple password
  const adminUsername = 'admin';
  const adminName = 'System Administrator';

  try {
    debugPrint('🔄 Admin Account Setup...');
    debugPrint('📧 Email: $adminEmail');

    UserCredential? credential;

    // DIRECTLY try to create the account without checking first
    try {
      credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: adminEmail,
        password: adminPassword,
      );
      debugPrint('✅ CREATED new Firebase Auth account');
    } on FirebaseAuthException catch (createErr) {
      if (createErr.code == 'email-already-in-use') {
        debugPrint('ℹ️ Account already exists');
        // Just continue - we'll update Firestore regardless
      } else if (createErr.code == 'weak-password') {
        debugPrint(
            '⚠️ Password too weak - this should not happen with "123456"');
        return;
      } else {
        debugPrint(
            '❌ Unexpected error: ${createErr.code} - ${createErr.message}');
        return;
      }
    }

    // Try to get the user by email using admin operations
    // Since we may not have a credential, query Firestore instead
    final usersSnapshot = await FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'admin')
        .limit(1)
        .get();

    String adminUID;
    if (usersSnapshot.docs.isNotEmpty) {
      // Admin already exists in Firestore
      adminUID = usersSnapshot.docs.first.id;
      debugPrint('✅ Found existing admin user: $adminUID');
    } else if (credential?.user != null) {
      // Just created new account
      adminUID = credential!.user!.uid;
      debugPrint('✅ Created new admin user: $adminUID');
    } else {
      debugPrint('⚠️ Could not determine admin user ID');
      return;
    }

    // Ensure Firestore document is complete
    debugPrint('📝 Writing Firestore admin document...');
    await FirebaseFirestore.instance.collection('users').doc(adminUID).set({
      'fullName': adminName,
      'username': adminUsername,
      'email': adminEmail,
      'phone': '0700000000',
      'nationalId': 'ADMIN000000000001',
      'role': 'admin',
      'isActive': true,
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    debugPrint('✅ ========== ADMIN READY ==========');
    debugPrint('📧 Email: $adminEmail');
    debugPrint('👤 Username: $adminUsername');
    debugPrint('🔐 Password: $adminPassword');
    debugPrint('=====================================');
  } catch (e) {
    debugPrint('❌ Admin seeding error: $e');
  }
}

class AkagaliConnectApp extends StatelessWidget {
  const AkagaliConnectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => ReportService()),
        ChangeNotifierProvider(create: (_) => AppSettingsService()),
      ],
      child: Builder(
        builder: (context) {
          final authService = context.watch<AuthService>();
          final appSettings = context.watch<AppSettingsService>();
          final currentUser = authService.currentUser;

          if (appSettings.isLoaded &&
              currentUser?.uid != appSettings.syncedUserId) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              context.read<AppSettingsService>().loadForUser(currentUser);
            });
          }

          return MaterialApp(
            title: 'AkagaliConnect',
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: appSettings.themeMode,
            locale: appSettings.locale,
            supportedLocales: const [
              Locale('en'),
              Locale('fr'),
            ],
            localeResolutionCallback: (locale, supportedLocales) {
              if (locale == null) {
                return const Locale('en');
              }
              for (final supported in supportedLocales) {
                if (supported.languageCode == locale.languageCode) {
                  return supported;
                }
              }
              return const Locale('en');
            },
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            initialRoute: '/',
            routes: {
              '/': (_) => const SplashScreen(),
              '/home': (_) => const HomeScreen(),
              '/admin': (_) => const AdminDashboard(),
            },
            debugShowCheckedModeBanner: false,
          );
        },
      ),
    );
  }
}
