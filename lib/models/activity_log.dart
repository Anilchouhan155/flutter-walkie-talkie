import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents an activity log entry in /flats/{flatId}/logs/{logId}.
class ActivityLog {
  final String id;
  final String roomName;
  final bool isOn;
  final String updatedByName;
  final DateTime? updatedAt;

  const ActivityLog({
    required this.id,
    required this.roomName,
    required this.isOn,
    required this.updatedByName,
    this.updatedAt,
  });

  factory ActivityLog.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return ActivityLog(
      id: doc.id,
      roomName: data['roomName'] as String? ?? '',
      isOn: (data['status'] as String?) == 'on',
      updatedByName: data['updatedByName'] as String? ?? 'Someone',
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'roomName': roomName,
      'status': isOn ? 'on' : 'off',
      'updatedByName': updatedByName,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  @override
  String toString() =>
      'ActivityLog(room: $roomName, isOn: $isOn, by: $updatedByName)';
}
