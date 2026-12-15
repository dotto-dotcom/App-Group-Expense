import 'package:cloud_firestore/cloud_firestore.dart';

class Settlement {
  final String id;
  final String fromUid;
  final String toUid;
  final int amount;
  final String note;
  final String createdBy;
  final DateTime? createdAt;

  const Settlement({
    required this.id,
    required this.fromUid,
    required this.toUid,
    required this.amount,
    this.note = '',
    required this.createdBy,
    this.createdAt,
  });

  factory Settlement.fromMap(String id, Map<String, dynamic> map) {
    return Settlement(
      id: id,
      fromUid: (map['fromUid'] as String?) ?? '',
      toUid: (map['toUid'] as String?) ?? '',
      amount: (map['amount'] as num?)?.toInt() ?? 0,
      note: (map['note'] as String?) ?? '',
      createdBy: (map['createdBy'] as String?) ?? '',
      createdAt: _parseTimestamp(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'fromUid': fromUid,
      'toUid': toUid,
      'amount': amount,
      'note': note,
      'createdBy': createdBy,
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
