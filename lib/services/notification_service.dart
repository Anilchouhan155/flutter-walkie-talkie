import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants.dart';
import 'firestore_service.dart';

/// Handles Firebase Cloud Messaging (FCM) setup and token management.
///
/// On mobile, push notifications inform flatmates when the AC status changes.
/// The token is saved to Firestore at /users/{uid}/fcmToken so the backend
/// (Cloud Functions or another client) can send targeted notifications.
class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirestoreService _firestoreService;

  NotificationService(this._firestoreService);

  /// Request notification permissions and register handlers.
  ///
  /// Call this after the user has completed onboarding.
  Future<void> initialize({required String uid}) async {
    // Check user preference
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(kPrefNotifications) ?? true;
    if (!enabled) return;

    // Request permission (iOS requires explicit grant)
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      debugPrint('[NotificationService] Permission denied');
      return;
    }

    // Get and save the FCM token
    await _refreshToken(uid);

    // Listen for token refreshes
    _messaging.onTokenRefresh.listen((token) async {
      debugPrint('[NotificationService] Token refreshed');
      await _firestoreService.updateFcmToken(uid, token);
    });

    // Foreground message handler
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint(
          '[NotificationService] Foreground message: ${message.notification?.title}');
      // The notification is shown automatically on Android via the system.
      // On iOS in foreground, you may want to show an in-app banner.
      // For now, we rely on the OS notification system.
    });

    // Background/terminated message tap handler
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('[NotificationService] Notification tapped: ${message.data}');
      // Navigate to the home screen if needed
    });

    // Check for the notification that launched the app from terminated state
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      debugPrint(
          '[NotificationService] Launched from notification: ${initialMessage.data}');
    }
  }

  Future<void> _refreshToken(String uid) async {
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        debugPrint('[NotificationService] FCM token: $token');
        await _firestoreService.updateFcmToken(uid, token);
      }
    } catch (e) {
      debugPrint('[NotificationService] Could not get token: $e');
    }
  }

  /// Disables notifications and removes the FCM token from Firestore.
  Future<void> disable(String uid) async {
    await _messaging.deleteToken();
    try {
      await _firestoreService.updateFcmToken(uid, '');
    } catch (_) {}
  }
}

/// Top-level handler for background/terminated FCM messages.
/// Must be a top-level function (not a class method).
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Firebase is already initialized in main.dart before this can be called.
  debugPrint('[FCM Background] ${message.notification?.title}');
}
