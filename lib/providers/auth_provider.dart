import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../repositories/auth_repository.dart';
import '../models/user_profile.dart';
import '../utils/result.dart';
import '../utils/email_verification.dart';

class AuthProvider extends ChangeNotifier {
  final AuthRepository _authRepository;

  User? _user;
  UserProfile? _userProfile;
  String? _error;
  bool _isLoading = false;
  bool _isProfileLoading = false;

  // Admins choose at login whether to use the app as an admin or as a
  // regular user. Only affects what the UI shows; Firestore rules still
  // decide what the account may do.
  static const _adminModeKey = 'admin_mode';
  bool _adminMode = true;

  AuthProvider(this._authRepository) {
    _user = _authRepository.currentUser;
    _loadAdminMode();
    _authRepository.authStateChanges.listen((user) async {
      _user = user;
      if (user != null) {
        await _loadUserProfile(user.uid);
      } else {
        _userProfile = null;
      }
      notifyListeners();
    });
  }

  // Getters
  User? get user => _user;
  UserProfile? get userProfile => _userProfile;
  bool get isAuthenticated => _user != null;
  bool get isLoading => _isLoading;
  bool get isProfileLoading => _isProfileLoading;
  String? get error => _error;
  String? get uid => _user?.uid;
  String? get email => _user?.email;

  /// An email + password account that has not confirmed its address yet.
  /// Firestore rules block posting until it has (see isVerified()).
  bool get needsEmailVerification => userNeedsEmailVerification(_user);

  /// Picks up changes made to the signed-in account outside the auth stream,
  /// such as the email becoming verified.
  void refreshUser() {
    _user = _authRepository.currentUser;
    notifyListeners();
  }

  /// Asks Firebase whether the address was confirmed meanwhile (the person
  /// clicked the emailed link and came back to the app). Returns true once
  /// it is; does nothing for accounts that don't need verification.
  Future<bool> checkEmailVerified() async {
    if (!needsEmailVerification) return isAuthenticated;
    final verified = await refreshEmailVerified();
    if (verified) refreshUser();
    return verified;
  }

  /// The account has the admin or superAdmin role.
  bool get isAdmin => _userProfile?.isAdmin ?? false;

  /// The account is an admin AND chose to use the app as an admin.
  bool get isAdminMode => isAdmin && _adminMode;

  Future<void> _loadAdminMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _adminMode = prefs.getBool(_adminModeKey) ?? true;
      notifyListeners();
    } catch (_) {
      // Keep the default.
    }
  }

  /// Remembers the choice made in the login role prompt.
  Future<void> setAdminMode(bool value) async {
    _adminMode = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_adminModeKey, value);
    } catch (_) {
      // The in-memory value still applies for this session.
    }
  }
  String get displayName => _userProfile?.name ?? _user?.email ?? 'User';

  // Load user profile from Firestore
  Future<void> _loadUserProfile(String uid) async {
    _isProfileLoading = true;
    notifyListeners();

    final result = await _authRepository.getUserProfile(uid);
    result.when(
      success: (profile) {
        _userProfile = profile;
      },
      failure: (message) {
        // Profile not found is okay
        _userProfile = null;
      },
    );

    _isProfileLoading = false;
    notifyListeners();
  }

  // Sign in with email and password
  Future<bool> signIn(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    final result = await _authRepository.signIn(email, password);
    final success = result.when(
      success: (credential) {
        _isLoading = false;
        notifyListeners();
        return true;
      },
      failure: (message) {
        _error = message;
        _isLoading = false;
        notifyListeners();
        return false;
      },
    );
    return success;
  }

  // Register with email and password
  Future<bool> register(String email, String password, String name, {String? phone}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    final result = await _authRepository.register(email, password, name, phone: phone);
    final success = result.when(
      success: (credential) {
        _isLoading = false;
        notifyListeners();
        return true;
      },
      failure: (message) {
        _error = message;
        _isLoading = false;
        notifyListeners();
        return false;
      },
    );
    return success;
  }

  // Sign out
  Future<void> signOut() async {
    _isLoading = true;
    notifyListeners();

    final result = await _authRepository.signOut();
    result.when(
      success: (_) {
        // Success
      },
      failure: (message) {
        _error = message;
      },
    );

    _isLoading = false;
    notifyListeners();
  }

  // Send password reset email
  Future<bool> sendPasswordReset(String email) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    final result = await _authRepository.sendPasswordReset(email);
    final success = result.when(
      success: (_) {
        _isLoading = false;
        notifyListeners();
        return true;
      },
      failure: (message) {
        _error = message;
        _isLoading = false;
        notifyListeners();
        return false;
      },
    );
    return success;
  }

  // Clear error
  void clearError() {
    _error = null;
    notifyListeners();
  }

  // Refresh user profile
  Future<void> refreshProfile() async {
    if (_user != null) {
      await _loadUserProfile(_user!.uid);
    }
  }
}
