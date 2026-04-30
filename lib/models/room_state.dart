import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a room document stored in /flats/{flatId}/rooms/{roomName}.
class RoomState {
  final String roomName;
  final bool isOn;
  final String updatedBy;
  final String updatedByName;
  final DateTime? updatedAt;

  const RoomState({
    required this.roomName,
    required this.isOn,
    required this.updatedBy,
    required this.updatedByName,
    this.updatedAt,
  });

  factory RoomState.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return RoomState(
      roomName: doc.id,
      isOn: (data['status'] as String?) == 'on',
      updatedBy: data['updatedBy'] as String? ?? '',
      updatedByName: data['updatedByName'] as String? ?? '',
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap({
    required String status,
    required String updatedBy,
    required String updatedByName,
  }) {
    return {
      'status': status,
      'updatedBy': updatedBy,
      'updatedByName': updatedByName,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Returns how long the AC has been on (null if off or no timestamp).
  Duration? get onDuration {
    if (!isOn || updatedAt == null) return null;
    return DateTime.now().difference(updatedAt!);
  }

  @override
  String toString() =>
      'RoomState(room: $roomName, isOn: $isOn, by: $updatedByName)';
}
