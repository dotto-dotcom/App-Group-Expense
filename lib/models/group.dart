import 'package:cloud_firestore/cloud_firestore.dart';

class Group {
  final String id;
  final String name;
  final String ownerId;
  final List<String> memberIds;
  final String inviteCode;
  final DateTime? createdAt;

  const Group({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.memberIds,
    required this.inviteCode,
    this.createdAt,
  });

  factory Group.fromMap(String id, Map<String, dynamic> map) {
    return Group(
      id: id,
      name: (map['name'] as String?) ?? '',
      ownerId: (map['ownerId'] as String?) ?? '',
      memberIds: List<String>.from(map['memberIds'] ?? const []),
      inviteCode: (map['inviteCode'] as String?) ?? '',
      createdAt: _parseTimestamp(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'ownerId': ownerId,
      'memberIds': memberIds,
      'inviteCode': inviteCode,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
    };
  }
}

DateTime? _parseTimestamp(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}
