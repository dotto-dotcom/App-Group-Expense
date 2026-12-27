import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/format.dart';
import '../../models/expense.dart';
import '../activity/activity_service.dart';

/// Service quản lý các khoản chi tiêu trong nhóm tại `groups/{groupId}/expenses`.
/// Thực hiện các thao tác: Thêm, Sửa, Xóa, Lấy chi tiết và Theo dõi theo thời gian thực (watchExpenses).
class ExpenseService {
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;
  final ActivityService? _activityServiceOverride;

  ExpenseService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    ActivityService? activityService,
  })  : _firestoreOverride = firestore,
        _authOverride = auth,
        _activityServiceOverride = activityService;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;
  ActivityService get _activityService =>
      _activityServiceOverride ?? ActivityService.instance;

  static final ExpenseService instance = ExpenseService();

  CollectionReference<Map<String, dynamic>> _expensesRef(String groupId) {
    return _firestore.collection('groups').doc(groupId).collection('expenses');
  }

  /// Streams danh sách khoản chi tiêu của [groupId] sắp xếp theo ngày mới nhất.
  Stream<List<Expense>> watchExpenses(String groupId) {
    return _expensesRef(groupId)
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => Expense.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  /// Lấy chi tiết một khoản chi tiêu dựa vào [groupId] và [expenseId].
  Future<Expense?> getExpense(String groupId, String expenseId) async {
    final doc = await _expensesRef(groupId).doc(expenseId).get();
    if (!doc.exists || doc.data() == null) return null;
    return Expense.fromMap(doc.id, doc.data()!);
  }

  /// Thêm khoản chi tiêu mới vào nhóm và tự động ghi log nhật ký hoạt động (C7).
  Future<String> addExpense({
    required String groupId,
    required String title,
    required int amount,
    required String paidBy,
    required String splitType,
    required Map<String, int> shares,
    required String category,
    required DateTime date,
    String note = '',
    bool hasReceipt = false,
    String? createdBy,
    String? paidByName,
  }) async {
    final actorUid = createdBy ?? _auth.currentUser?.uid ?? paidBy;

    final expenseMap = {
      'title': title.trim(),
      'amount': amount,
      'paidBy': paidBy,
      'splitType': splitType,
      'shares': shares,
      'category': category.trim(),
      'date': Timestamp.fromDate(date),
      'note': note.trim(),
      'hasReceipt': hasReceipt,
      'createdBy': actorUid,
      'createdAt': FieldValue.serverTimestamp(),
    };

    final docRef = await _expensesRef(groupId).add(expenseMap);

    final payerLabel = paidByName ?? paidBy;
    await _activityService.log(
      groupId,
      'expense_add',
      '$payerLabel đã thêm ${title.trim()} ${formatVnd(amount)}',
      docRef.id,
      actorUid,
    );

    return docRef.id;
  }

  /// Cập nhật thông tin khoản chi tiêu và ghi log nhật ký hoạt động.
  Future<void> updateExpense({
    required String groupId,
    required String expenseId,
    required String title,
    required int amount,
    required String paidBy,
    required String splitType,
    required Map<String, int> shares,
    required String category,
    required DateTime date,
    String note = '',
    bool hasReceipt = false,
    String? actorName,
  }) async {
    final uid = _auth.currentUser?.uid ?? paidBy;

    final updateData = {
      'title': title.trim(),
      'amount': amount,
      'paidBy': paidBy,
      'splitType': splitType,
      'shares': shares,
      'category': category.trim(),
      'date': Timestamp.fromDate(date),
      'note': note.trim(),
      'hasReceipt': hasReceipt,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _expensesRef(groupId).doc(expenseId).update(updateData);

    final actorLabel = actorName ?? 'Một thành viên';
    await _activityService.log(
      groupId,
      'expense_update',
      '$actorLabel đã cập nhật khoản chi ${title.trim()} (${formatVnd(amount)})',
      expenseId,
      uid,
    );
  }

  /// Xóa khoản chi tiêu và ghi log nhật ký hoạt động.
  Future<void> deleteExpense({
    required String groupId,
    required Expense expense,
    String? actorName,
  }) async {
    await _expensesRef(groupId).doc(expense.id).delete();

    final uid = _auth.currentUser?.uid ?? expense.createdBy;
    final actorLabel = actorName ?? 'Một thành viên';
    await _activityService.log(
      groupId,
      'expense_delete',
      '$actorLabel đã xóa khoản chi ${expense.title} (${formatVnd(expense.amount)})',
      expense.id,
      uid,
    );
  }

  // ---------------------------------------------------------------------------
  // Thuật toán hỗ trợ phân chia chi tiêu (Split Types: equal, exact, percent)
  // ---------------------------------------------------------------------------

  /// Tính toán số tiền từng người chia theo các cơ chế splitType khác nhau.
  ///
  /// - `equal`: Chia đều [totalAmount] cho [selectedUids]. Phần dư nhỏ (vài đồng) cộng vào người đầu tiên.
  /// - `exact`: Giữ nguyên [rawExactShares] do người dùng nhập.
  /// - `percent`: Tính số tiền = [totalAmount] * ([percentShares] / 100).
  static Map<String, int> calculateShares({
    required int totalAmount,
    required String splitType,
    required List<String> selectedUids,
    Map<String, int>? rawExactShares,
    Map<String, double>? rawPercentShares,
  }) {
    if (selectedUids.isEmpty || totalAmount <= 0) return {};

    final result = <String, int>{};

    if (splitType == 'equal') {
      final n = selectedUids.length;
      final baseShare = totalAmount ~/ n;
      final remainder = totalAmount % n;

      for (var i = 0; i < n; i++) {
        final uid = selectedUids[i];
        result[uid] = baseShare + (i == 0 ? remainder : 0);
      }
    } else if (splitType == 'exact') {
      if (rawExactShares != null) {
        for (final uid in selectedUids) {
          result[uid] = rawExactShares[uid] ?? 0;
        }
      }
    } else if (splitType == 'percent') {
      if (rawPercentShares != null) {
        int assignedTotal = 0;
        for (var i = 0; i < selectedUids.length; i++) {
          final uid = selectedUids[i];
          final pct = rawPercentShares[uid] ?? 0.0;
          if (i == selectedUids.length - 1) {
            // Phần dư gán cho người cuối để tổng chính xác 100%
            result[uid] = totalAmount - assignedTotal;
          } else {
            final share = (totalAmount * (pct / 100.0)).round();
            result[uid] = share;
            assignedTotal += share;
          }
        }
      }
    }

    return result;
  }
}
