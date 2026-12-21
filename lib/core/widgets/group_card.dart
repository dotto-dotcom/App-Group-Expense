import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'user_avatar.dart';

/// [GroupCard] hiển thị thông tin nhóm chi tiêu trên danh sách nhóm.
/// Hiển thị tên nhóm, số lượng thành viên, tổng chi tiêu và số tiền người dùng cần trả/nhận.
class GroupCard extends StatelessWidget {
  final String groupName;
  final int memberCount;
  final double? totalExpense;
  final double? userBalance;
  final String? imageUrl;
  final VoidCallback? onTap;

  const GroupCard({
    super.key,
    required this.groupName,
    required this.memberCount,
    this.totalExpense,
    this.userBalance,
    this.imageUrl,
    this.onTap,
  });

  String _formatAmount(double val) {
    final formatter = NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');
    return formatter.format(val.abs());
  }

  @override
  Widget build(BuildContext context) {
    // Determine balance color & text
    Color balanceColor = Colors.grey.shade600;
    String balanceText = 'Đã hòa tiền';

    if (userBalance != null) {
      if (userBalance! > 0) {
        balanceColor = Colors.green;
        balanceText = 'Được nhận ${_formatAmount(userBalance!)}';
      } else if (userBalance! < 0) {
        balanceColor = Colors.redAccent;
        balanceText = 'Cần trả ${_formatAmount(userBalance!)}';
      }
    }

    return Card(
      elevation: 0.5,
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Row(
            children: [
              UserAvatar(
                imageUrl: imageUrl,
                name: groupName,
                radius: 26,
              ),
              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      groupName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$memberCount thành viên',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    balanceText,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: balanceColor,
                    ),
                  ),
                  if (totalExpense != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Tổng: ${_formatAmount(totalExpense!)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
