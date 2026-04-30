import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Handles Firebase Anonymous Authentication.
///
/// The app uses anonymous sign-in so users don't need to create accounts.
/// The UID is stable per device until sign-out or app uninstall.
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Returns the currently signed-in user, or null.
  User? get currentUser => _auth.currentUser;

  /// Stream of auth state changes.
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Signs in anonymously if not already signed in.
  /// Returns the [User] on success.
  Future<User> signInAnonymously() async {
    try {
      // If already signed in, return current user
      if (_auth.currentUser != null) {
        debugPrint('[AuthService] Already signed in: ${_auth.currentUser!.uid}');
        return _auth.currentUser!;
      }

      final credential = await _auth.signInAnonymously();
      debugPrint('[AuthService] Signed in anonymously: ${credential.user!.uid}');
      return credential.user!;
    } on FirebaseAuthException catch (e) {
      debugPrint('[AuthService] Auth error: ${e.code} - ${e.message}');
      rethrow;
    }
  }

  /// Signs out the current user.
  Future<void> signOut() async {
    await _auth.signOut();
    debugPrint('[AuthService] Signed out');
  }

  /// Returns current UID or empty string.
  String get uid => _auth.currentUser?.uid ?? '';
}
