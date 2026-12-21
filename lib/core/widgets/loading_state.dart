import 'package:flutter/material.dart';

/// [LoadingState] hiển thị màn hình / khu vực đang tải dữ liệu với hiệu ứng chờ.
class LoadingState extends StatelessWidget {
  final String message;
  final Color? color;

  const LoadingState({
    super.key,
    this.message = 'Đang tải dữ liệu...',
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? Theme.of(context).primaryColor;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(effectiveColor),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
