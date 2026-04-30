import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants.dart';
import '../models/activity_log.dart';
import '../models/coord_request.dart';
import '../models/room_state.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../services/sound_service.dart';
import '../services/walkie_talkie_service.dart';

// ---------------------------------------------------------------------------
// Service providers
// ---------------------------------------------------------------------------

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

final firestoreServiceProvider =
    Provider<FirestoreService>((ref) => FirestoreService());

final soundServiceProvider = Provider<SoundService>((ref) {
  final service = SoundService();
  ref.onDispose(service.dispose);
  return service;
});

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService(ref.read(firestoreServiceProvider));
});

// ---------------------------------------------------------------------------
// Auth state
// ---------------------------------------------------------------------------

/// Provides the current Firebase User (null if not signed in).
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.read(authServiceProvider).authStateChanges;
});

/// Provides the current user's UID, empty string if not signed in.
final currentUidProvider = Provider<String>((ref) {
  return ref.watch(authStateProvider).value?.uid ?? '';
});

// ---------------------------------------------------------------------------
// User profile
// ---------------------------------------------------------------------------

/// Streams the current user's Firestore profile document.
final userProfileProvider = StreamProvider<UserProfile?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid.isEmpty) return const Stream.empty();
  return ref.read(firestoreServiceProvider).userProfileStream(uid);
});

/// Returns true if the user has completed onboarding.
final isOnboardedProvider = Provider<bool>((ref) {
  final profile = ref.watch(userProfileProvider).value;
  if (profile == null) return false;
  return profile.name.isNotEmpty &&
      profile.flatId.isNotEmpty &&
      profile.room.isNotEmpty;
});

// ---------------------------------------------------------------------------
// Rooms
// ---------------------------------------------------------------------------

/// Streams all room states for the user's flat.
final roomsProvider = StreamProvider<List<RoomState>>((ref) {
  final profile = ref.watch(userProfileProvider).value;
  if (profile == null || profile.flatId.isEmpty) return const Stream.empty();
  return ref.read(firestoreServiceProvider).roomsStream(profile.flatId);
});

/// Returns the number of ACs currently on.
final acOnCountProvider = Provider<int>((ref) {
  final rooms = ref.watch(roomsProvider).value ?? [];
  return rooms.where((r) => r.isOn).length;
});

// ---------------------------------------------------------------------------
// Activity logs
// ---------------------------------------------------------------------------

/// Streams the last N activity log entries.
final activityLogsProvider = StreamProvider<List<ActivityLog>>((ref) {
  final profile = ref.watch(userProfileProvider).value;
  if (profile == null || profile.flatId.isEmpty) return const Stream.empty();
  return ref
      .read(firestoreServiceProvider)
      .logsStream(profile.flatId, limit: kMaxLogEntries);
});

// ---------------------------------------------------------------------------
// Coordination requests
// ---------------------------------------------------------------------------

/// Streams active coordination requests for the user's flat.
final coordRequestsProvider = StreamProvider<List<CoordRequest>>((ref) {
  final profile = ref.watch(userProfileProvider).value;
  if (profile == null || profile.flatId.isEmpty) return const Stream.empty();
  return ref.read(firestoreServiceProvider).requestsStream(profile.flatId);
});

/// Returns coordination requests NOT sent by the current user.
final incomingRequestsProvider = Provider<List<CoordRequest>>((ref) {
  final uid = ref.watch(currentUidProvider);
  final requests = ref.watch(coordRequestsProvider).value ?? [];
  return requests.where((r) => r.fromUid != uid && !r.isExpired).toList();
});

// ---------------------------------------------------------------------------
// High-load detection
// ---------------------------------------------------------------------------

/// Returns the DateTime when 2+ ACs first came on together (null if < 2 on).
/// Used to compute whether the 5-min high-load trigger has elapsed.
final highLoadStartProvider =
    StateProvider<DateTime?>((ref) => null);

/// Watch rooms and update high-load start time accordingly.
final highLoadWatcherProvider = Provider<void>((ref) {
  final count = ref.watch(acOnCountProvider);
  final notifier = ref.read(highLoadStartProvider.notifier);

  if (count >= kHighLoadThreshold) {
    // Only set the start time once when it crosses the threshold
    if (ref.read(highLoadStartProvider) == null) {
      notifier.state = DateTime.now();
    }
  } else {
    notifier.state = null;
  }
});

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

/// Async provider for SharedPreferences.
final sharedPreferencesProvider =
    FutureProvider<SharedPreferences>((ref) => SharedPreferences.getInstance());

/// Sound AC-on preference.
final soundAcOnProvider = StateNotifierProvider<BoolPrefNotifier, bool>((ref) {
  return BoolPrefNotifier(ref, kPrefSoundAcOn, defaultValue: true);
});

/// Sound AC-off preference.
final soundAcOffProvider = StateNotifierProvider<BoolPrefNotifier, bool>((ref) {
  return BoolPrefNotifier(ref, kPrefSoundAcOff, defaultValue: true);
});

/// Push notifications preference.
final notificationsEnabledProvider =
    StateNotifierProvider<BoolPrefNotifier, bool>((ref) {
  return BoolPrefNotifier(ref, kPrefNotifications, defaultValue: true);
});

// ---------------------------------------------------------------------------
// Walkie-Talkie
// ---------------------------------------------------------------------------

/// Provides the WalkieTalkieService, initialized lazily when the profile loads.
final walkieTalkieServiceProvider =
    ChangeNotifierProvider<WalkieTalkieService>((ref) {
  final profile = ref.watch(userProfileProvider).value;
  final uid = ref.watch(currentUidProvider);

  final service = WalkieTalkieService(
    flatId: profile?.flatId ?? '',
    uid: uid,
    userName: profile?.name ?? '',
  );

  if (profile != null && profile.flatId.isNotEmpty) {
    service.initialize();
  }

  ref.onDispose(service.disconnect);
  return service;
});

/// Streams walkie-talkie statuses from Firestore.
final walkieStatusesProvider = StreamProvider<Map<String, dynamic>>((ref) {
  final profile = ref.watch(userProfileProvider).value;
  if (profile == null || profile.flatId.isEmpty) return const Stream.empty();
  return ref.read(firestoreServiceProvider).walkieStatusesStream(profile.flatId);
});

/// Streams the current "talking" document.
final walkieTalkingProvider = StreamProvider<Map<String, dynamic>?>((ref) {
  final profile = ref.watch(userProfileProvider).value;
  if (profile == null || profile.flatId.isEmpty) return const Stream.empty();
  return ref.read(firestoreServiceProvider).walkieTalkingStream(profile.flatId);
});

/// Streams incoming pings.
final walkiePingProvider = StreamProvider<Map<String, dynamic>?>((ref) {
  final profile = ref.watch(userProfileProvider).value;
  if (profile == null || profile.flatId.isEmpty) return const Stream.empty();
  return ref.read(firestoreServiceProvider).walkiePingStream(profile.flatId);
});

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// A [StateNotifier] that persists a boolean to [SharedPreferences].
class BoolPrefNotifier extends StateNotifier<bool> {
  final Ref _ref;
  final String _key;

  BoolPrefNotifier(this._ref, this._key, {required bool defaultValue})
      : super(defaultValue) {
    _load(defaultValue);
  }

  Future<void> _load(bool defaultValue) async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(_key) ?? defaultValue;
  }

  Future<void> toggle() async {
    state = !state;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, state);
  }

  Future<void> setValue(bool value) async {
    state = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}
