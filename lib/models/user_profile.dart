import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a user document stored in /users/{uid}.
class UserProfile {
  final String uid;
  final String name;
  final String flatId;
  final String room;
  final String? fcmToken;

  const UserProfile({
    required this.uid,
    required this.name,
    required this.flatId,
    required this.room,
    this.fcmToken,
  });

  /// Creates a [UserProfile] from a Firestore document snapshot.
  factory UserProfile.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserProfile(
      uid: doc.id,
      name: data['name'] as String? ?? '',
      flatId: data['flatId'] as String? ?? '',
      room: data['room'] as String? ?? '',
      fcmToken: data['fcmToken'] as String?,
    );
  }

  /// Converts to a map for writing to Firestore.
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'flatId': flatId,
      'room': room,
      if (fcmToken != null) 'fcmToken': fcmToken,
    };
  }

  UserProfile copyWith({
    String? name,
    String? flatId,
    String? room,
    String? fcmToken,
  }) {
    return UserProfile(
      uid: uid,
      name: name ?? this.name,
      flatId: flatId ?? this.flatId,
      room: room ?? this.room,
      fcmToken: fcmToken ?? this.fcmToken,
    );
  }

  @override
  String toString() =>
      'UserProfile(uid: $uid, name: $name, flatId: $flatId, room: $room)';
}
