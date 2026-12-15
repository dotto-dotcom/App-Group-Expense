import 'package:app_group_expense/core/format.dart';
import 'package:app_group_expense/features/balances/balance_service.dart';
import 'package:app_group_expense/models/expense.dart';
import 'package:app_group_expense/models/settlement.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Expense makeExpense({
    required String id,
    required int amount,
    required String paidBy,
    required Map<String, int> shares,
  }) {
    return Expense(
      id: id,
      title: 'Test $id',
      amount: amount,
      paidBy: paidBy,
      splitType: 'equal',
      shares: shares,
      category: 'Ăn uống',
      date: DateTime(2026, 12, 1),
      createdBy: paidBy,
    );
  }

  Settlement makeSettlement({
    required String id,
    required String fromUid,
    required String toUid,
    required int amount,
  }) {
    return Settlement(
      id: id,
      fromUid: fromUid,
      toUid: toUid,
      amount: amount,
      createdBy: fromUid,
    );
  }

  /// Helper verifying that applying [transfers] settles every balance in [net] to 0.
  void expectTransfersSettleAll(
    Map<String, int> net,
    List<DebtTransfer> transfers,
  ) {
    final remaining = Map<String, int>.from(net);
    for (final t in transfers) {
      expect(t.amount, greaterThan(0));
      remaining[t.fromUid] = (remaining[t.fromUid] ?? 0) + t.amount;
      remaining[t.toUid] = (remaining[t.toUid] ?? 0) - t.amount;
    }
    for (final value in remaining.values) {
      expect(value, 0);
    }
  }

  group('BalanceService.computeNet & simplifyDebts (C1 & C2)', () {
    test('Case 1: Tất cả bằng 0 (không có khoản chi hoặc đã cân bằng)', () {
      final netEmpty = BalanceService.computeNet(
        const [],
        const [],
        memberIds: const ['A', 'B', 'C'],
      );
      expect(netEmpty, {'A': 0, 'B': 0, 'C': 0});
      expect(BalanceService.simplifyDebts(netEmpty), isEmpty);

      // Equal reciprocal expenses cancel out to 0
      final expenses = [
        makeExpense(
          id: 'e1',
          amount: 100000,
          paidBy: 'A',
          shares: const {'A': 50000, 'B': 50000},
        ),
        makeExpense(
          id: 'e2',
          amount: 100000,
          paidBy: 'B',
          shares: const {'A': 50000, 'B': 50000},
        ),
      ];
      final netZero = BalanceService.computeNet(expenses, const []);
      expect(netZero, {'A': 0, 'B': 0});
      expect(BalanceService.simplifyDebts(netZero), isEmpty);
    });

    test('Case 2: 2 người (1 khoản chi chia đôi)', () {
      final expenses = [
        makeExpense(
          id: 'e1',
          amount: 200000,
          paidBy: 'A',
          shares: const {'A': 100000, 'B': 100000},
        ),
      ];
      final net = BalanceService.computeNet(expenses, const []);
      expect(net, {'A': 100000, 'B': -100000});

      final transfers = BalanceService.simplifyDebts(net);
      expect(transfers, const [
        DebtTransfer(fromUid: 'B', toUid: 'A', amount: 100000),
      ]);
      expectTransfersSettleAll(net, transfers);
    });

    test('Case 3: 3 người nợ vòng (A nợ B, B nợ C -> A trả C)', () {
      // B paid 100k for A -> A owes B 100k
      // C paid 100k for B -> B owes C 100k
      final expenses = [
        makeExpense(
          id: 'e1',
          amount: 100000,
          paidBy: 'B',
          shares: const {'A': 100000},
        ),
        makeExpense(
          id: 'e2',
          amount: 100000,
          paidBy: 'C',
          shares: const {'B': 100000},
        ),
      ];
      final net = BalanceService.computeNet(expenses, const []);
      expect(net, {'A': -100000, 'B': 0, 'C': 100000});

      final transfers = BalanceService.simplifyDebts(net);
      expect(transfers, const [
        DebtTransfer(fromUid: 'A', toUid: 'C', amount: 100000),
      ]);
      expectTransfersSettleAll(net, transfers);
    });

    test('Case 4: Chia đều 4 người (tối đa n - 1 = 3 lượt chuyển)', () {
      final expenses = [
        makeExpense(
          id: 'e1',
          amount: 400000,
          paidBy: 'A',
          shares: const {
            'A': 100000,
            'B': 100000,
            'C': 100000,
            'D': 100000,
          },
        ),
      ];
      final net = BalanceService.computeNet(expenses, const []);
      expect(net, {
        'A': 300000,
        'B': -100000,
        'C': -100000,
        'D': -100000,
      });

      final transfers = BalanceService.simplifyDebts(net);
      expect(transfers.length, lessThanOrEqualTo(3));
      expect(transfers.length, 3);
      expectTransfersSettleAll(net, transfers);
    });

    test('Case 5: Sau khi đã thanh toán một phần', () {
      final expenses = [
        makeExpense(
          id: 'e1',
          amount: 300000,
          paidBy: 'A',
          shares: const {'A': 100000, 'B': 100000, 'C': 100000},
        ),
      ];
      final settlements = [
        makeSettlement(
          id: 's1',
          fromUid: 'B',
          toUid: 'A',
          amount: 60000,
        ),
      ];
      final net = BalanceService.computeNet(expenses, settlements);
      expect(net, {'A': 140000, 'B': -40000, 'C': -100000});

      final transfers = BalanceService.simplifyDebts(net);
      expect(transfers, const [
        DebtTransfer(fromUid: 'C', toUid: 'A', amount: 100000),
        DebtTransfer(fromUid: 'B', toUid: 'A', amount: 40000),
      ]);
      expectTransfersSettleAll(net, transfers);
    });

    test('Case 6: Nhiều người trả và nhiều người nợ vẫn tối đa n - 1 lượt', () {
      final expenses = [
        makeExpense(
          id: 'e1',
          amount: 320000,
          paidBy: 'A',
          shares: const {'A': 80000, 'B': 80000, 'C': 80000, 'D': 80000},
        ),
        makeExpense(
          id: 'e2',
          amount: 200000,
          paidBy: 'B',
          shares: const {'A': 50000, 'B': 50000, 'C': 50000, 'D': 50000},
        ),
      ];
      final net = BalanceService.computeNet(expenses, const []);
      final totalNet = net.values.fold<int>(0, (sum, v) => sum + v);
      expect(totalNet, 0);

      final transfers = BalanceService.simplifyDebts(net);
      expect(transfers.length, lessThanOrEqualTo(net.length - 1));
      expectTransfersSettleAll(net, transfers);
    });
  });

  group('Core formatting helpers', () {
    test('formatVnd formats integer VND with Vietnamese dots', () {
      expect(formatVnd(300000), '300.000 đ');
      expect(formatVnd(0), '0 đ');
      expect(formatVnd(-150000), '-150.000 đ');
    });

    test('formatCompactVnd formats large values compactly for charts', () {
      expect(formatCompactVnd(1200000), '1,2 tr');
      expect(formatCompactVnd(2000000), '2 tr');
      expect(formatCompactVnd(500000), '500 k');
      expect(formatCompactVnd(800), '800 đ');
    });

    test('formatRelativeTime returns Vietnamese relative strings', () {
      final now = DateTime(2026, 12, 15, 14, 0);
      expect(
        formatRelativeTime(now.subtract(const Duration(seconds: 30)), now: now),
        'Vừa xong',
      );
      expect(
        formatRelativeTime(now.subtract(const Duration(minutes: 5)), now: now),
        '5 phút trước',
      );
      expect(
        formatRelativeTime(now.subtract(const Duration(hours: 3)), now: now),
        '3 giờ trước',
      );
      expect(
        formatRelativeTime(now.subtract(const Duration(days: 2)), now: now),
        '2 ngày trước',
      );
    });
  });
}
