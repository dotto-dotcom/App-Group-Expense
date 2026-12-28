import 'package:app_group_expense/features/expenses/expense_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ExpenseService.calculateShares Unit Tests', () {
    test('calculateShares equal split distributes total correctly', () {
      final uids = ['user1', 'user2', 'user3'];
      final shares = ExpenseService.calculateShares(
        totalAmount: 300000,
        splitType: 'equal',
        selectedUids: uids,
      );

      expect(shares['user1'], equals(100000));
      expect(shares['user2'], equals(100000));
      expect(shares['user3'], equals(100000));
    });

    test('calculateShares equal split handles remainder rounding', () {
      final uids = ['user1', 'user2', 'user3'];
      final shares = ExpenseService.calculateShares(
        totalAmount: 100000,
        splitType: 'equal',
        selectedUids: uids,
      );

      final totalSum = shares.values.fold<int>(0, (sum, val) => sum + val);
      expect(totalSum, equals(100000));
      expect(shares['user1'], equals(33334));
      expect(shares['user2'], equals(33333));
      expect(shares['user3'], equals(33333));
    });

    test('calculateShares exact split respects provided values', () {
      final uids = ['user1', 'user2'];
      final shares = ExpenseService.calculateShares(
        totalAmount: 150000,
        splitType: 'exact',
        selectedUids: uids,
        rawExactShares: {'user1': 100000, 'user2': 50000},
      );

      expect(shares['user1'], equals(100000));
      expect(shares['user2'], equals(50000));
    });

    test('calculateShares percent split calculates exact percentages', () {
      final uids = ['user1', 'user2'];
      final shares = ExpenseService.calculateShares(
        totalAmount: 200000,
        splitType: 'percent',
        selectedUids: uids,
        rawPercentShares: {'user1': 60.0, 'user2': 40.0},
      );

      expect(shares['user1'], equals(120000));
      expect(shares['user2'], equals(80000));
    });
  });
}
