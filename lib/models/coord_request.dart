import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a coordination request in /flats/{flatId}/requests/{requestId}.
///
/// A request is created when one flatmate turns on their AC while another
/// flatmate's AC is already on, asking if they want to coordinate (turn off).
class CoordRequest {
  final String id;
  final String fromUid;
  final String fromName;
  final String fromRoom;
  final DateTime? createdAt;
  final DateTime? expireAt;

  const CoordRequest({
    required this.id,
    required this.fromUid,
    required this.fromName,
    required this.fromRoom,
    this.createdAt,
    this.expireAt,
  });

  factory CoordRequest.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return CoordRequest(
      id: doc.id,
      fromUid: data['fromUid'] as String? ?? '',
      fromName: data['fromName'] as String? ?? '',
      fromRoom: data['fromRoom'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      expireAt: (data['expireAt'] as Timestamp?)?.toDate(),
    );
  }

  /// Whether this request has expired.
  bool get isExpired {
    if (expireAt == null) return false;
    return DateTime.now().isAfter(expireAt!);
  }

  Map<String, dynamic> toMap() {
    return {
      'fromUid': fromUid,
      'fromName': fromName,
      'fromRoom': fromRoom,
      'createdAt': FieldValue.serverTimestamp(),
      'expireAt': expireAt != null
          ? Timestamp.fromDate(expireAt!)
          : null,
    };
  }

  @override
  String toString() =>
      'CoordRequest(from: $fromName, room: $fromRoom, expired: $isExpired)';
}
