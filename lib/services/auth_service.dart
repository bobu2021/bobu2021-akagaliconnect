import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_model.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? _firebaseUser;
  UserModel? _currentUser;
  bool _isLoading = false;

  /// Live subscription to the Firestore user document.
  /// Replaced every time the auth state changes.
  StreamSubscription<DocumentSnapshot>? _profileSub;

  User? get firebaseUser => _firebaseUser;
  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _firebaseUser != null && _currentUser != null;

  AuthService() {
    _auth.authStateChanges().listen((user) {
      _firebaseUser = user;

      // Cancel any previous profile listener
      _profileSub?.cancel();
      _profileSub = null;

      if (user != null) {
        // Subscribe to real-time updates — always fresh from Firestore server,
        // so a role change in Firebase Console is reflected instantly.
        _profileSub =
            _firestore.collection('users').doc(user.uid).snapshots().listen(
          (doc) {
            if (doc.exists) {
              _currentUser = UserModel.fromFirestore(doc);
            } else {
              // If user doc doesn't exist, create a default one from Firebase Auth
              _createDefaultUserDocument(user);
            }
            notifyListeners();
          },
          onError: (e) {
            debugPrint('Profile stream error: $e');
            // On error, create a minimal user to avoid infinite loading
            if (_currentUser == null) {
              _currentUser = UserModel(
                uid: user.uid,
                fullName: user.displayName ?? 'User',
                phone: user.phoneNumber ?? '',
                nationalId: 'N/A',
                role: 'citizen',
                isActive: true,
                createdAt: DateTime.now(),
              );
              notifyListeners();
            }
          },
        );
      } else {
        _currentUser = null;
        notifyListeners();
      }
    });
  }

  /// Creates a default user document in Firestore if it doesn't exist
  Future<void> _createDefaultUserDocument(User firebaseUser) async {
    try {
      final userRef = _firestore.collection('users').doc(firebaseUser.uid);

      await userRef.set({
        'fullName': firebaseUser.displayName ?? 'User',
        'phone': firebaseUser.phoneNumber ?? '',
        'nationalId': 'N/A',
        'role': 'citizen', // Default role
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // After creating, fetch and set the current user
      final doc = await userRef.get();
      if (doc.exists) {
        _currentUser = UserModel.fromFirestore(doc);
        notifyListeners();
      }
      debugPrint('✅ Default user document created for ${firebaseUser.uid}');
    } catch (e) {
      debugPrint('Error creating default user document: $e');
    }
  }

  Future<String?> login(String email, String password) async {
    try {
      _isLoading = true;
      notifyListeners();

      debugPrint('🔑 AuthService.login() called');
      debugPrint('   Email/Username input: $email');
      debugPrint('   Password length: ${password.length}');

      // Build the list of emails to try:
      // 1. nationalId-based email (current registration format)
      // 2. username-based email (fallback for older/admin accounts)
      final emailsToTry = <String>[];

      if (email.endsWith('@akagaliconnect.rw')) {
        final username = email.replaceAll('@akagaliconnect.rw', '');

        // Look up Firestore for this username to get nationalId
        try {
          final query = await _firestore
              .collection('users')
              .where('username', isEqualTo: username)
              .limit(1)
              .get();
          if (query.docs.isNotEmpty) {
            final nationalId =
                (query.docs.first.data()['nationalId'] as String? ?? '')
                    .replaceAll('-', '')
                    .trim();
            if (nationalId.isNotEmpty) {
              emailsToTry.add('${nationalId.toLowerCase()}@akagaliconnect.rw');
              debugPrint('   Primary email (nationalId): ${emailsToTry.first}');
            }
          }
        } catch (e) {
          debugPrint('   Firestore lookup error: $e');
        }

        // Always add username-based email as fallback (covers admin + legacy accounts)
        emailsToTry.add(email);
        debugPrint('   Fallback email (username): $email');
      } else {
        emailsToTry.add(email);
      }

      if (emailsToTry.isEmpty) {
        _isLoading = false;
        notifyListeners();
        return 'Account not found. Please check your username.';
      }

      // Try each email format until one succeeds
      UserCredential? userCred;
      FirebaseAuthException? lastError;
      for (final tryEmail in emailsToTry) {
        try {
          userCred = await _auth.signInWithEmailAndPassword(
            email: tryEmail,
            password: password,
          );
          debugPrint('✅ Signed in with: $tryEmail');
          break;
        } on FirebaseAuthException catch (e) {
          lastError = e;
          debugPrint('   Failed with $tryEmail: ${e.code}');
        }
      }

      if (userCred == null) {
        throw lastError!;
      }

      debugPrint('✅ Firebase Auth sign-in successful: ${userCred.user?.uid}');

      _isLoading = false;
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      notifyListeners();

      debugPrint('❌ AuthService login failed');
      debugPrint('   Code: ${e.code}');
      debugPrint('   Message: ${e.message}');

      // Provide user-friendly error messages
      String errorMessage;
      switch (e.code) {
        case 'user-not-found':
          errorMessage =
              'No account found for this username. Please check your username or contact your administrator.';
          break;
        case 'wrong-password':
        case 'invalid-credential':
          errorMessage = 'Incorrect username or password. Please try again.';
          break;
        case 'invalid-email':
          errorMessage = 'Invalid username format.';
          break;
        case 'user-disabled':
          errorMessage =
              'This account has been disabled. Contact your administrator.';
          break;
        case 'too-many-requests':
          errorMessage =
              'Too many login attempts. Please wait a moment and try again.';
          break;
        default:
          errorMessage = e.message ?? 'Login failed. Please try again.';
      }
      return errorMessage;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      debugPrint('❌ Unexpected login error: $e');
      return 'An unexpected error occurred. Please check your internet connection.';
    }
  }

  Future<String?> register({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    required String nationalId,
    String role = 'citizen',
    String? village,
    String? cell,
    String? sector,
    String? district,
    String? username,
  }) async {
    try {
      _isLoading = true;
      notifyListeners();

      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      await _firestore.collection('users').doc(userCredential.user!.uid).set({
        'fullName': fullName,
        'phone': phone,
        'nationalId': nationalId,
        'username': username,
        'role': role,
        'village': village,
        'cell': cell,
        'sector': sector,
        'district': district,
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // ✅ SECURITY: Immediately sign out the newly created user
      // This prevents automatic access to the new account
      // The new account can only be accessed by explicit login
      debugPrint('✅ New user "$fullName" registered successfully');
      debugPrint('   Signing out new user to prevent automatic access...');

      await _auth.signOut();

      // Wait a bit longer to ensure auth state listener processes the signOut
      // before allowing navigation
      await Future.delayed(const Duration(milliseconds: 800));

      debugPrint('   ✅ New user successfully logged out');
      // Note: The auth state listener will handle clearing the session
      // and the app will redirect to login screen

      _isLoading = false;
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      notifyListeners();
      return e.message ?? 'Registration failed';
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return e.toString();
    }
  }

  Future<void> logout() async {
    try {
      debugPrint('🚪 LOGOUT initiated');
      debugPrint('   Cancelling profile subscription...');
      _profileSub?.cancel();
      _profileSub = null;

      debugPrint('   Signing out from Firebase Auth...');
      await _auth.signOut();

      debugPrint('   Clearing user state...');
      _firebaseUser = null;
      _currentUser = null;

      debugPrint('✅ LOGOUT complete');
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Logout error: $e');
    }
  }

  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final user = _auth.currentUser;
      final email = user?.email;
      if (user == null || email == null) {
        return 'You must be signed in to change your password.';
      }

      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
      return null;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        return 'Current password is incorrect.';
      }
      if (e.code == 'requires-recent-login') {
        return 'Please sign in again before changing your password.';
      }
      return e.message ?? 'Could not change password.';
    } catch (e) {
      debugPrint('Password update error: $e');
      return 'Could not change password.';
    }
  }

  Future<String?> updatePhoneNumber(String phone) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        return 'You must be signed in to update your phone number.';
      }

      await _firestore.collection('users').doc(user.uid).set(
        {'phone': phone},
        SetOptions(merge: true),
      );

      return null;
    } catch (e) {
      debugPrint('Phone update error: $e');
      return 'Could not update phone number.';
    }
  }

  Future<void> updateFcmToken(String token) async {
    try {
      if (_firebaseUser != null) {
        await _firestore
            .collection('users')
            .doc(_firebaseUser!.uid)
            .update({'fcmToken': token});
      }
    } catch (e) {
      debugPrint('Update FCM token error: $e');
    }
  }

  @override
  void dispose() {
    _profileSub?.cancel();
    super.dispose();
  }
}
