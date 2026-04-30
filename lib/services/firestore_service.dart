import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../constants.dart';
import '../models/activity_log.dart';
import '../models/coord_request.dart';
import '../models/room_state.dart';
import '../models/user_profile.dart';

/// All Firestore read/write operations for AC Sync.
///
/// Data model mirrors the web app exactly:
///   /users/{uid}
///   /flats/{flatId}
///   /flats/{flatId}/rooms/{roomName}
///   /flats/{flatId}/logs/{logId}
///   /flats/{flatId}/requests/{requestId}
///   /flats/{flatId}/walkie/{doc}
class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ---------------------------------------------------------------------------
  // User Profile
  // ---------------------------------------------------------------------------

  /// Returns a reference to the user document.
  DocumentReference<Map<String, dynamic>> _userRef(String uid) =>
      _db.collection(kUsersCollection).doc(uid);

  /// Saves (creates or overwrites) a user profile.
  Future<void> saveUserProfile(UserProfile profile) async {
    await _userRef(profile.uid).set(profile.toMap(), SetOptions(merge: true));
    debugPrint('[FirestoreService] Saved user profile: ${profile.uid}');
  }

  /// Fetches a user profile once.
  Future<UserProfile?> getUserProfile(String uid) async {
    final doc = await _userRef(uid).get();
    if (!doc.exists) return null;
    return UserProfile.fromDoc(doc);
  }

  /// Real-time stream of the user's profile.
  Stream<UserProfile?> userProfileStream(String uid) {
    return _userRef(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserProfile.fromDoc(doc);
    });
  }

  /// Updates only the FCM token in the user document.
  Future<void> updateFcmToken(String uid, String token) async {
    await _userRef(uid).update({'fcmToken': token});
  }

  // ---------------------------------------------------------------------------
  // Flat
  // ---------------------------------------------------------------------------

  DocumentReference<Map<String, dynamic>> _flatRef(String flatId) =>
      _db.collection(kFlatsCollection).doc(flatId);

  /// Creates or merges the flat document.
  Future<void> saveFlatInfo({
    required String flatId,
    required String type,
  }) async {
    await _flatRef(flatId).set({
      'number': flatId,
      'type': type,
    }, SetOptions(merge: true));
  }

  // ---------------------------------------------------------------------------
  // Rooms
  // ---------------------------------------------------------------------------

  CollectionReference<Map<String, dynamic>> _roomsRef(String flatId) =>
      _flatRef(flatId).collection(kRoomsCollection);

  DocumentReference<Map<String, dynamic>> _roomRef(
          String flatId, String roomName) =>
      _roomsRef(flatId).doc(roomName);

  /// Real-time stream of all rooms in a flat.
  Stream<List<RoomState>> roomsStream(String flatId) {
    return _roomsRef(flatId).snapshots().map((snap) {
      return snap.docs.map(RoomState.fromDoc).toList()
        ..sort((a, b) => a.roomName.compareTo(b.roomName));
    });
  }

  /// Updates a room's status and writes an activity log entry.
  Future<void> updateRoom({
    required String flatId,
    required String roomName,
    required bool isOn,
    required String uid,
    required String userName,
  }) async {
    final batch = _db.batch();

    // Update room document
    batch.set(_roomRef(flatId, roomName), {
      'status': isOn ? 'on' : 'off',
      'updatedBy': uid,
      'updatedByName': userName,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // Write activity log
    final logRef = _flatRef(flatId).collection(kLogsCollection).doc();
    batch.set(logRef, {
      'roomName': roomName,
      'status': isOn ? 'on' : 'off',
      'updatedByName': userName,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
    debugPrint(
        '[FirestoreService] Updated room $roomName -> ${isOn ? "on" : "off"}');
  }

  // ---------------------------------------------------------------------------
  // Activity Logs
  // ---------------------------------------------------------------------------

  /// Real-time stream of the last [limit] log entries, ordered by newest first.
  Stream<List<ActivityLog>> logsStream(String flatId,
      {int limit = kMaxLogEntries}) {
    return _flatRef(flatId)
        .collection(kLogsCollection)
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(ActivityLog.fromDoc).toList());
  }

  // ---------------------------------------------------------------------------
  // Coordination Requests
  // ---------------------------------------------------------------------------

  CollectionReference<Map<String, dynamic>> _requestsRef(String flatId) =>
      _flatRef(flatId).collection(kRequestsCollection);

  /// Real-time stream of active (non-expired) coordination requests.
  Stream<List<CoordRequest>> requestsStream(String flatId) {
    final now = Timestamp.fromDate(DateTime.now());
    return _requestsRef(flatId)
        .where('expireAt', isGreaterThan: now)
        .snapshots()
        .map((snap) => snap.docs.map(CoordRequest.fromDoc).toList());
  }

  /// Sends a new coordination request.
  Future<void> sendCoordRequest({
    required String flatId,
    required String fromUid,
    required String fromName,
    required String fromRoom,
  }) async {
    final expireAt = DateTime.now()
        .add(Duration(minutes: kRequestExpireMinutes));

    await _requestsRef(flatId).add({
      'fromUid': fromUid,
      'fromName': fromName,
      'fromRoom': fromRoom,
      'createdAt': FieldValue.serverTimestamp(),
      'expireAt': Timestamp.fromDate(expireAt),
    });
    debugPrint('[FirestoreService] Sent coord request from $fromName');
  }

  /// Deletes a coordination request (dismiss).
  Future<void> deleteCoordRequest(String flatId, String requestId) async {
    await _requestsRef(flatId).doc(requestId).delete();
  }

  // ---------------------------------------------------------------------------
  // Walkie-Talkie Statuses
  // ---------------------------------------------------------------------------

  DocumentReference<Map<String, dynamic>> _walkieStatusesRef(String flatId) =>
      _flatRef(flatId).collection(kWalkieCollection).doc(kWalkieStatusesDoc);

  /// Real-time stream of all walkie-talkie statuses.
  Stream<Map<String, dynamic>> walkieStatusesStream(String flatId) {
    return _walkieStatusesRef(flatId).snapshots().map((doc) {
      if (!doc.exists) return {};
      return doc.data() as Map<String, dynamic>;
    });
  }

  /// Updates this user's walkie status.
  Future<void> setWalkieStatus({
    required String flatId,
    required String uid,
    required bool available,
    required String name,
  }) async {
    await _walkieStatusesRef(flatId).set({
      uid: {'available': available, 'name': name},
    }, SetOptions(merge: true));
  }

  /// Removes this user's walkie status on disconnect.
  Future<void> removeWalkieStatus(String flatId, String uid) async {
    await _walkieStatusesRef(flatId).update({
      uid: FieldValue.delete(),
    });
  }

  // ---------------------------------------------------------------------------
  // Walkie-Talkie Talking
  // ---------------------------------------------------------------------------

  DocumentReference<Map<String, dynamic>> _walkieTalkingRef(String flatId) =>
      _flatRef(flatId).collection(kWalkieCollection).doc(kWalkieTalkingDoc);

  Stream<Map<String, dynamic>?> walkieTalkingStream(String flatId) {
    return _walkieTalkingRef(flatId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return doc.data();
    });
  }

  Future<void> setWalkieTalking(
      String flatId, String uid, String name) async {
    await _walkieTalkingRef(flatId).set({'uid': uid, 'name': name});
  }

  Future<void> clearWalkieTalking(String flatId) async {
    await _walkieTalkingRef(flatId).delete();
  }

  // ---------------------------------------------------------------------------
  // Walkie-Talkie Ping
  // ---------------------------------------------------------------------------

  DocumentReference<Map<String, dynamic>> _walkiePingRef(String flatId) =>
      _flatRef(flatId).collection(kWalkieCollection).doc(kWalkiePingDoc);

  Stream<Map<String, dynamic>?> walkiePingStream(String flatId) {
    return _walkiePingRef(flatId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return doc.data();
    });
  }

  Future<void> sendPing(
      String flatId, String from, String fromName) async {
    await _walkiePingRef(flatId).set({
      'from': from,
      'fromName': fromName,
      'ts': FieldValue.serverTimestamp(),
    });
  }
}
