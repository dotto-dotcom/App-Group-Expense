import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/empty_state.dart';
import '../../core/widgets/expense_card.dart';
import '../../core/widgets/loading_state.dart';
import '../../models/app_user.dart';
import '../../models/expense.dart';
import '../groups/group_service.dart';
import 'expense_service.dart';

/// Tab hiển thị danh sách các khoản chi tiêu trong nhóm.
/// Sử dụng [ExpenseCard] của Huy để render từng item và hỗ trợ xem chi tiết / thêm mới.
class ExpensesView extends StatefulWidget {
  final String groupId;

  const ExpensesView({
    super.key,
    required this.groupId,
  });

  @override
  State<ExpensesView> createState() => _ExpensesViewState();
}

class _ExpensesViewState extends State<ExpensesView> {
  late final Stream<List<Expense>> _expensesStream;
  Map<String, AppUser> _membersMap = {};

  @override
  void initState() {
    super.initState();
    _expensesStream = ExpenseService.instance.watchExpenses(widget.groupId);
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    try {
      final membersMap = await GroupService.instance.members(widget.groupId);
      if (mounted) {
        setState(() {
          _membersMap = membersMap;
        });
      }
    } catch (e) {
      debugPrint('Error loading members for expenses view: $e');
    }
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Ăn uống':
        return Icons.restaurant;
      case 'Di chuyển':
        return Icons.directions_car;
      case 'Mua sắm':
        return Icons.shopping_bag;
      case 'Giải trí':
        return Icons.sports_esports;
      case 'Nhà cửa':
        return Icons.home;
      case 'Hóa đơn':
        return Icons.receipt_long;
      case 'Khác':
      default:
        return Icons.payments;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<Expense>>(
        stream: _expensesStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const LoadingState(message: 'Đang tải danh sách chi tiêu...');
          }

          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Lỗi khi tải danh sách chi tiêu: ${snapshot.error}',
                style: const TextStyle(color: Colors.redAccent),
              ),
            );
          }

          final expenses = snapshot.data ?? [];

          if (expenses.isEmpty) {
            return EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Chưa có khoản chi tiêu nào',
              description: 'Hãy bấm nút "+" bên dưới để thêm khoản chi đầu tiên cho nhóm',
              actionLabel: 'Thêm chi tiêu',
              onAction: () => context.push('/groups/${widget.groupId}/expenses/add'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.only(top: 8, bottom: 80),
            itemCount: expenses.length,
            itemBuilder: (context, index) {
              final expense = expenses[index];
              final payer = _membersMap[expense.paidBy];
              final payerName = payer?.displayName ?? expense.paidBy;

              return ExpenseCard(
                title: expense.title,
                amount: expense.amount.toDouble(),
                paidBy: payerName,
                date: _formatDate(expense.date),
                category: expense.category,
                categoryIcon: _getCategoryIcon(expense.category),
                splitMembersCount: expense.shares.length,
                onTap: () {
                  context.push(
                    '/groups/${widget.groupId}/expenses/${expense.id}',
                  );
                },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/groups/${widget.groupId}/expenses/add'),
        icon: const Icon(Icons.add),
        label: const Text('Thêm chi tiêu'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return 'Hôm nay';
    }
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }
}
