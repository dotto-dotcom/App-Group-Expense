import 'package:cloud_firestore/cloud_firestore.dart';

class Activity {
  final String id;
  final String type; // e.g. 'expense_add', 'expense_edit', 'expense_delete', 'settlement_add', 'settlement_delete'
  final String actorUid;
  final String text;
  final String? refId;
  final DateTime? createdAt;

  const Activity({
    required this.id,
    required this.type,
    required this.actorUid,
    required this.text,
    this.refId,
    this.createdAt,
  });

  factory Activity.fromMap(String id, Map<String, dynamic> map) {
    return Activity(
      id: id,
      type: (map['type'] as String?) ?? 'info',
      actorUid: (map['actorUid'] as String?) ?? '',
      text: (map['text'] as String?) ?? '',
      refId: map['refId'] as String?,
      createdAt: _parseTimestamp(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type,
      'actorUid': actorUid,
      'text': text,
      if (refId != null) 'refId': refId,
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
