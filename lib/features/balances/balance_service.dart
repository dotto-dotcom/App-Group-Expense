import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/format.dart';
import '../../models/app_user.dart';
import '../../models/expense.dart';
import '../../models/group.dart';
import '../../models/settlement.dart';
import '../activity/activity_service.dart';

/// Represents a simplified transfer suggestion: [fromUid] pays [toUid] [amount] VND.
class DebtTransfer {
  final String fromUid;
  final String toUid;
  final int amount;

  const DebtTransfer({
    required this.fromUid,
    required this.toUid,
    required this.amount,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DebtTransfer &&
          runtimeType == other.runtimeType &&
          fromUid == other.fromUid &&
          toUid == other.toUid &&
          amount == other.amount;

  @override
  int get hashCode => Object.hash(fromUid, toUid, amount);

  @override
  String toString() => 'DebtTransfer($fromUid -> $toUid: $amount)';
}

/// Service for computing group net balances (C1), simplifying debts (C2),
/// and managing settlements in `groups/{id}/settlements` (C3, C4, C8).
class BalanceService {
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;
  final ActivityService? _activityServiceOverride;

  BalanceService({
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

  static final BalanceService instance = BalanceService();

  // ---------------------------------------------------------------------------
  // Pure Dart algorithms (C1 & C2) — unit tested in test/balance_test.dart
  // ---------------------------------------------------------------------------

  /// Computes net balance per member UID in VND (int).
  ///
  /// Positive value: member is owed money ("được nhận").
  /// Negative value: member owes money ("còn nợ").
  /// Zero: settled.
  static Map<String, int> computeNet(
    List<Expense> expenses,
    List<Settlement> settlements, {
    Iterable<String> memberIds = const [],
  }) {
    final net = <String, int>{
      for (final uid in memberIds) uid: 0,
    };

    for (final expense in expenses) {
      net[expense.paidBy] = (net[expense.paidBy] ?? 0) + expense.amount;
      for (final entry in expense.shares.entries) {
        net[entry.key] = (net[entry.key] ?? 0) - entry.value;
      }
    }

    for (final settlement in settlements) {
      net[settlement.fromUid] =
          (net[settlement.fromUid] ?? 0) + settlement.amount;
      net[settlement.toUid] = (net[settlement.toUid] ?? 0) - settlement.amount;
    }

    assert(() {
      final total = net.values.fold<int>(0, (acc, value) => acc + value);
      return total == 0;
    }(), 'Total net balance across all members must equal 0');

    return net;
  }

  /// Simplifies net balances into at most `n - 1` transfers using a greedy algorithm.
  ///
  /// Matches the largest debtor (`net < 0`) with the largest creditor (`net > 0`)
  /// repeatedly until all non-zero balances are settled.
  static List<DebtTransfer> simplifyDebts(Map<String, int> netBalances) {
    final creditors = <_BalanceNode>[];
    final debtors = <_BalanceNode>[];

    for (final entry in netBalances.entries) {
      if (entry.value > 0) {
        creditors.add(_BalanceNode(entry.key, entry.value));
      } else if (entry.value < 0) {
        debtors.add(_BalanceNode(entry.key, -entry.value));
      }
    }

    final transfers = <DebtTransfer>[];

    int compareDesc(_BalanceNode a, _BalanceNode b) {
      final byAmount = b.amount.compareTo(a.amount);
      if (byAmount != 0) return byAmount;
      return a.uid.compareTo(b.uid);
    }

    while (creditors.isNotEmpty && debtors.isNotEmpty) {
      creditors.sort(compareDesc);
      debtors.sort(compareDesc);

      final creditor = creditors.first;
      final debtor = debtors.first;
      final transferAmount = min(debtor.amount, creditor.amount);

      if (transferAmount > 0) {
        transfers.add(
          DebtTransfer(
            fromUid: debtor.uid,
            toUid: creditor.uid,
            amount: transferAmount,
          ),
        );
      }

      debtor.amount -= transferAmount;
      creditor.amount -= transferAmount;

      if (debtor.amount == 0) debtors.removeAt(0);
      if (creditor.amount == 0) creditors.removeAt(0);
    }

    return transfers;
  }

  // ---------------------------------------------------------------------------
  // Firestore operations
  // ---------------------------------------------------------------------------

  CollectionReference<Map<String, dynamic>> _settlementsRef(String groupId) {
    return _firestore
        .collection('groups')
        .doc(groupId)
        .collection('settlements');
  }

  CollectionReference<Map<String, dynamic>> _expensesRef(String groupId) {
    return _firestore.collection('groups').doc(groupId).collection('expenses');
  }

  /// Streams all settlements of [groupId] ordered by newest first (C4).
  Stream<List<Settlement>> watchSettlements(String groupId) {
    return _settlementsRef(groupId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => Settlement.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  /// Streams all expenses of [groupId].
  ///
  /// Once Huy's `ExpenseService.watchExpenses(groupId)` is merged, this can
  /// delegate directly to it.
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

  /// Streams all groups that [uid] belongs to (used by C8 `SummaryCard`).
  Stream<List<Group>> watchUserGroups(String uid) {
    return _firestore
        .collection('groups')
        .where('memberIds', arrayContains: uid)
        .snapshots()
        .map(
          (snap) =>
              snap.docs.map((doc) => Group.fromMap(doc.id, doc.data())).toList(),
        );
  }

  /// Fetches member profiles for [groupId].
  ///
  /// Once Hoang's `GroupService.members(groupId)` is merged, this can delegate
  /// directly to it.
  Future<Map<String, AppUser>> fetchMembers(String groupId) async {
    final groupDoc = await _firestore.collection('groups').doc(groupId).get();
    final memberIds = List<String>.from(
      groupDoc.data()?['memberIds'] ?? const [],
    );
    if (memberIds.isEmpty) return {};

    final usersSnap = await _firestore
        .collection('users')
        .where(FieldPath.documentId, whereIn: memberIds.take(30).toList())
        .get();

    return {
      for (final doc in usersSnap.docs)
        doc.id: AppUser.fromMap(doc.id, doc.data()),
    };
  }

  /// Computes the current net balance for [uid] in [groupId].
  ///
  /// Provided for Hoang's A8 (check before allowing a member to leave a group).
  Future<int> netBalance(String groupId, String uid) async {
    final results = await Future.wait([
      _expensesRef(groupId).get(),
      _settlementsRef(groupId).get(),
    ]);

    final expenses = results[0]
        .docs
        .map((doc) => Expense.fromMap(doc.id, doc.data()))
        .toList();
    final settlements = results[1]
        .docs
        .map((doc) => Settlement.fromMap(doc.id, doc.data()))
        .toList();

    final net = computeNet(expenses, settlements);
    return net[uid] ?? 0;
  }

  /// Records a new settlement (C3) and logs an activity entry (C7).
  Future<String> addSettlement({
    required String groupId,
    required String fromUid,
    required String toUid,
    required int amount,
    String note = '',
    String? createdBy,
    String? fromName,
    String? toName,
  }) async {
    final actorUid = createdBy ?? _auth.currentUser?.uid ?? fromUid;
    final docRef = await _settlementsRef(groupId).add({
      'fromUid': fromUid,
      'toUid': toUid,
      'amount': amount,
      'note': note.trim(),
      'createdBy': actorUid,
      'createdAt': FieldValue.serverTimestamp(),
    });

    final payerLabel = fromName ?? fromUid;
    final receiverLabel = toName ?? toUid;
    await _activityService.log(
      groupId,
      'settlement_add',
      '$payerLabel đã thanh toán ${formatVnd(amount)} cho $receiverLabel',
      docRef.id,
      actorUid,
    );

    return docRef.id;
  }

  /// Deletes a settlement record (C4) and logs an activity entry (C7).
  Future<void> deleteSettlement({
    required String groupId,
    required Settlement settlement,
    String? actorName,
  }) async {
    await _settlementsRef(groupId).doc(settlement.id).delete();

    final uid = _auth.currentUser?.uid ?? settlement.createdBy;
    final actorLabel = actorName ?? 'Một thành viên';
    await _activityService.log(
      groupId,
      'settlement_delete',
      '$actorLabel đã xóa giao dịch thanh toán ${formatVnd(settlement.amount)}',
      settlement.id,
      uid,
    );
  }
}

class _BalanceNode {
  final String uid;
  int amount;

  _BalanceNode(this.uid, this.amount);
}
