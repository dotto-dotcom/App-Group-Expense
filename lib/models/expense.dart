import 'package:cloud_firestore/cloud_firestore.dart';

class Expense {
  final String id;
  final String title;
  final int amount;
  final String paidBy;
  final String splitType; // 'equal' | 'exact' | 'percent'
  final Map<String, int> shares; // uid -> int VND
  final String category;
  final DateTime date;
  final String note;
  final bool hasReceipt;
  final String createdBy;
  final DateTime? createdAt;

  const Expense({
    required this.id,
    required this.title,
    required this.amount,
    required this.paidBy,
    required this.splitType,
    required this.shares,
    required this.category,
    required this.date,
    this.note = '',
    this.hasReceipt = false,
    required this.createdBy,
    this.createdAt,
  });

  factory Expense.fromMap(String id, Map<String, dynamic> map) {
    final rawShares = (map['shares'] as Map<String, dynamic>?) ?? const {};
    final parsedShares = <String, int>{
      for (final entry in rawShares.entries)
        entry.key: (entry.value as num).toInt(),
    };

    return Expense(
      id: id,
      title: (map['title'] as String?) ?? '',
      amount: (map['amount'] as num?)?.toInt() ?? 0,
      paidBy: (map['paidBy'] as String?) ?? '',
      splitType: (map['splitType'] as String?) ?? 'equal',
      shares: parsedShares,
      category: (map['category'] as String?) ?? 'Khác',
      date: _parseTimestamp(map['date']) ?? DateTime.now(),
      note: (map['note'] as String?) ?? '',
      hasReceipt: (map['hasReceipt'] as bool?) ?? false,
      createdBy: (map['createdBy'] as String?) ?? '',
      createdAt: _parseTimestamp(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'amount': amount,
      'paidBy': paidBy,
      'splitType': splitType,
      'shares': shares,
      'category': category,
      'date': Timestamp.fromDate(date),
      'note': note,
      'hasReceipt': hasReceipt,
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
