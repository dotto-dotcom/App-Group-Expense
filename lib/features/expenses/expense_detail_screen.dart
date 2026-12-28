import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/app_user.dart';
import '../../models/expense.dart';
import '../auth/user_avatar.dart';
import '../groups/group_service.dart';
import 'expense_service.dart';

/// Màn hình Xem chi tiết khoản chi tiêu trong nhóm.
/// Hiển thị người trả, tổng tiền, danh mục, hóa đơn, ghi chú và danh sách phân chia tiền từng người.
class ExpenseDetailScreen extends StatefulWidget {
  final String groupId;
  final String expenseId;

  const ExpenseDetailScreen({
    super.key,
    required this.groupId,
    required this.expenseId,
  });

  @override
  State<ExpenseDetailScreen> createState() => _ExpenseDetailScreenState();
}

class _ExpenseDetailScreenState extends State<ExpenseDetailScreen> {
  Expense? _expense;
  Map<String, AppUser> _membersMap = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        ExpenseService.instance.getExpense(widget.groupId, widget.expenseId),
        GroupService.instance.members(widget.groupId),
      ]);

      setState(() {
        _expense = results[0] as Expense?;
        _membersMap = results[1] as Map<String, AppUser>;
      });
    } catch (e) {
      debugPrint('Error loading expense details: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _confirmDelete() async {
    if (_expense == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa khoản chi'),
        content: Text('Bạn có chắc chắn muốn xóa khoản chi "${_expense!.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        await ExpenseService.instance.deleteExpense(
          groupId: widget.groupId,
          expense: _expense!,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Đã xóa khoản chi thành công!'),
              backgroundColor: Colors.green,
            ),
          );
          context.pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Không thể xóa khoản chi: $e'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    }
  }

  String _getSplitTypeLabel(String type) {
    switch (type) {
      case 'exact':
        return 'Số tiền cụ thể';
      case 'percent':
        return 'Theo phần trăm (%)';
      case 'equal':
      default:
        return 'Chia đều';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết khoản chi')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_expense == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết khoản chi')),
        body: const Center(child: Text('Khoản chi không tồn tại hoặc đã bị xóa.')),
      );
    }

    final expense = _expense!;
    final payer = _membersMap[expense.paidBy];
    final payerName = payer?.displayName ?? expense.paidBy;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết khoản chi'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Sửa khoản chi',
            onPressed: () async {
              await context.push('/groups/${widget.groupId}/expenses/${widget.expenseId}/edit');
              _loadData();
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            tooltip: 'Xóa khoản chi',
            onPressed: _confirmDelete,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppTheme.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header khoản chi
            Center(
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Colors.indigo.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.receipt_long,
                      size: 32,
                      color: Colors.indigo,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    expense.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    formatVnd(expense.amount),
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Colors.redAccent,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTheme.spaceLg),

            // Thẻ thông tin chi tiết
            Card(
              elevation: 0.5,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildInfoRow(
                      icon: Icons.person_outline,
                      label: 'Người trả tiền',
                      valueWidget: Row(
                        children: [
                          UserAvatar(user: payer, radius: 14),
                          const SizedBox(width: 8),
                          Text(
                            payerName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.category_outlined,
                      label: 'Danh mục',
                      value: expense.category,
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.calendar_today_outlined,
                      label: 'Ngày chi tiêu',
                      value: DateFormat('dd/MM/yyyy HH:mm').format(expense.date),
                    ),
                    const Divider(height: 24),
                    _buildInfoRow(
                      icon: Icons.pie_chart_outline,
                      label: 'Cách chia tiền',
                      value: _getSplitTypeLabel(expense.splitType),
                    ),
                    if (expense.hasReceipt) ...[
                      const Divider(height: 24),
                      _buildInfoRow(
                        icon: Icons.receipt_outlined,
                        label: 'Chứng từ/Hóa đơn',
                        valueWidget: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Có hóa đơn',
                            style: TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (expense.note.isNotEmpty) ...[
                      const Divider(height: 24),
                      _buildInfoRow(
                        icon: Icons.notes_outlined,
                        label: 'Ghi chú',
                        value: expense.note,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppTheme.spaceLg),

            // Danh sách phân chia tiền
            const Text(
              'Phân chia chi tiết',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            Card(
              elevation: 0.5,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.all(12),
                itemCount: expense.shares.length,
                separatorBuilder: (context, index) => const Divider(height: 16),
                itemBuilder: (context, index) {
                  final uid = expense.shares.keys.elementAt(index);
                  final shareAmount = expense.shares[uid] ?? 0;
                  final member = _membersMap[uid];

                  return Row(
                    children: [
                      UserAvatar(user: member, radius: 18),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          member?.displayName ?? uid,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Text(
                        formatVnd(shareAmount),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.indigo,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    String? value,
    Widget? valueWidget,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.indigo),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade600,
          ),
        ),
        const Spacer(),
        if (valueWidget != null)
          valueWidget
        else if (value != null)
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: Colors.black87,
            ),
          ),
      ],
    );
  }
}
