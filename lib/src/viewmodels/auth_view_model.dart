import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({AuthService? authService})
      : _authService = authService ?? AuthService();

  final AuthService _authService;
  bool _isLoading = false;

  bool get isLoading => _isLoading;
  User? get currentUser => _authService.currentUser;

  Future<void> signIn({
    required String email,
    required String password,
  }) {
    return _run(() => _authService.signIn(email: email, password: password));
  }

  Future<void> createAccount({
    required String name,
    required String email,
    required String password,
  }) {
    return _run(
      () => _authService.createAccount(
        name: name,
        email: email,
        password: password,
      ),
    );
  }

  Future<void> signInWithGoogle() => _run(_authService.signInWithGoogle);

  Future<void> sendPasswordResetEmail({required String email}) {
    return _run(() => _authService.sendPasswordResetEmail(email: email));
  }

  Future<void> signOut() => _run(_authService.signOut);

  Future<void> updateDisplayName(String name) {
    return _run(() => _authService.updateDisplayName(name));
  }

  String loginErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'The email or password is incorrect.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      default:
        return error.message ?? 'Unable to sign in. Please try again.';
    }
  }

  /// Null when the user simply closed the Google page.
  String? googleErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'canceled':
      case 'web-context-canceled':
      case 'web-context-cancelled':
      case 'user-cancelled':
        return null;
      case 'operation-not-allowed':
        return 'Google sign-in is not enabled in Firebase yet.';
      case 'account-exists-with-different-credential':
        return 'This email already has an account. Sign in with your password.';
      case 'network-request-failed':
        return 'No internet connection. Please try again.';
      default:
        return error.message ?? 'Google sign-in failed. Please try again.';
    }
  }

  String signUpErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'email-already-in-use':
        return 'An account already exists for this email.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Choose a stronger password.';
      case 'operation-not-allowed':
        return 'Email and password sign-up is not enabled in Firebase.';
      case 'network-request-failed':
        return 'Could not reach Firebase. Check your internet connection and try again.';
      default:
        return error.message ??
            'Unable to create your account. Please try again.';
    }
  }

  String passwordResetErrorMessage(FirebaseAuthException error) {
    if (error.code == 'invalid-email') {
      return 'Please enter a valid email address.';
    }
    return error.message ?? 'Unable to send the reset email.';
  }

  Future<void> _run(Future<void> Function() operation) async {
    _isLoading = true;
    notifyListeners();
    try {
      await operation();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
