// ─── Auth Provider ────────────────────────────────────────────────────────────
// lib/providers/auth_provider.dart

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final NotificationService _notificationService = NotificationService();

  AuthStatus _status = AuthStatus.unknown;
  UserModel? _user;
  bool _isLoading = false;
  String? _errorMessage;

  // Getters
  AuthStatus get status => _status;
  UserModel? get user => _user;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  String? get userRole => _user?.role;

  AuthProvider() {
    _init();
  }

  void _init() {
    // ── Check if user is already logged in immediately ──
    // Firebase persists sessions — currentUser is available instantly
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      // User already logged in — load profile immediately
      _loadUserProfile(currentUser.uid);
    }

    // ── Also listen for auth state changes ──
    // This handles login, logout, token refresh
    _authService.authStateChanges.listen((User? firebaseUser) async {
      if (firebaseUser != null) {
        // Only load if we don't have user data yet
        if (_user == null || _user!.uid != firebaseUser.uid) {
          await _loadUserProfile(firebaseUser.uid);
        }
      } else {
        // User signed out
        _status = AuthStatus.unauthenticated;
        _user = null;
        notifyListeners();
      }
    });

    // ── Safety fallback — only if no current user ──
    if (currentUser == null) {
      Future.delayed(const Duration(seconds: 5), () {
        if (_status == AuthStatus.unknown) {
          _status = AuthStatus.unauthenticated;
          notifyListeners();
        }
      });
    }
  }

  Future<void> _loadUserProfile(String uid) async {
    try {
      final userProfile = await _authService.getUserProfile(uid);
      if (userProfile != null) {
        _user = userProfile;
        _status = AuthStatus.authenticated;

        // Update FCM token silently
        try {
          final token = await _notificationService.getFCMToken();
          if (token != null) {
            await _authService.updateFCMToken(uid, token);
          }
        } catch (_) {}
      } else {
        _status = AuthStatus.authenticated;
      }
    } catch (e) {
      // Even if Firestore fails keep user logged in
      _status = AuthStatus.authenticated;
    }
    notifyListeners();
  }

  // ─── Register ────────────────────────────────────────────────────

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String role,
    String? bloodGroup,
  }) async {
    _setLoading(true);
    try {
      final credential = await _authService.registerWithEmail(
        email: email,
        password: password,
      );

      String? fcmToken;
      try {
        fcmToken = await _notificationService.getFCMToken();
      } catch (e) {
        fcmToken = null;
      }

      final user = UserModel(
        uid: credential.user!.uid,
        name: name,
        email: email,
        phone: phone,
        role: role,
        bloodGroup: bloodGroup,
        fcmToken: fcmToken,
        isVerified: false,
        isActive: true,
        createdAt: DateTime.now(),
      );

      await _authService.createUserProfile(user);

      _user = user;
      _status = AuthStatus.authenticated;
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage = 'Registration failed: $e';
      _setLoading(false);
      return false;
    }
  }

  // ─── Login ───────────────────────────────────────────────────────

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    try {
      await _authService.loginWithEmail(email: email, password: password);
      _setLoading(false);
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = _authErrorMessage(e.code);
      _setLoading(false);
      return false;
    }
  }

  // ─── Sign Out ────────────────────────────────────────────────────

  Future<void> signOut() async {
    await _authService.signOut();
    _user = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  // ─── Helpers ─────────────────────────────────────────────────────

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  String _authErrorMessage(String code) {
    switch (code) {
      case 'user-not-found':
        return 'No account found with this email.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'network-request-failed':
        return 'Network error. Check your connection.';
      default:
        return 'Authentication failed. Please try again.';
    }
  }
}