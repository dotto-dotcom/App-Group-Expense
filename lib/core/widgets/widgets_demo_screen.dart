import 'package:flutter/material.dart';
import 'widgets.dart';

/// [WidgetsDemoScreen] là màn hình mẫu hiển thị danh sách các Reusable Widgets
/// do thành viên Huy phát triển để kiểm tra và xem trước giao diện.
class WidgetsDemoScreen extends StatefulWidget {
  const WidgetsDemoScreen({super.key});

  @override
  State<WidgetsDemoScreen> createState() => _WidgetsDemoScreenState();
}

class _WidgetsDemoScreenState extends State<WidgetsDemoScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoadingButton = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Thử nghiệm Giao diện - Huy',
        showBackButton: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '1. Ảnh đại diện',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Row(
              children: [
                UserAvatar(name: 'Uông Huy', radius: 24),
                SizedBox(width: 12),
                UserAvatar(name: 'Chi Tiêu Nhóm', radius: 24, showBorder: true),
                SizedBox(width: 12),
                UserAvatar(name: 'Trần Nam', radius: 24, backgroundColor: Colors.orange),
              ],
            ),
            const Divider(height: 32),

            const Text(
              '2. Nút bấm tùy chỉnh',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            CustomButton(
              text: 'Nút bấm chính',
              onPressed: () => _showMessage('Bạn vừa bấm: Nút bấm chính'),
            ),
            const SizedBox(height: 10),
            CustomButton(
              text: 'Nút bấm viền',
              isOutlined: true,
              onPressed: () => _showMessage('Bạn vừa bấm: Nút bấm viền'),
            ),
            const SizedBox(height: 10),
            CustomButton(
              text: _isLoadingButton ? 'Đang xử lý...' : 'Bấm thử Nút Loading (2 giây)',
              isLoading: _isLoadingButton,
              onPressed: () {
                setState(() => _isLoadingButton = true);
                Future.delayed(const Duration(seconds: 2), () {
                  if (mounted) {
                    setState(() => _isLoadingButton = false);
                    _showMessage('Đã tải xong dữ liệu!');
                  }
                });
              },
            ),
            const Divider(height: 32),

            const Text(
              '3. Ô nhập liệu tùy chỉnh',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            CustomTextField(
              controller: _emailController,
              label: 'Email',
              hintText: 'Nhập email của bạn',
              prefixIcon: Icons.email_outlined,
            ),
            const SizedBox(height: 12),
            CustomTextField(
              controller: _passwordController,
              label: 'Mật khẩu',
              hintText: 'Nhập mật khẩu',
              isPassword: true,
              prefixIcon: Icons.lock_outline,
            ),
            const SizedBox(height: 12),
            CustomButton(
              text: 'Kiểm tra nhập liệu',
              isOutlined: true,
              onPressed: () {
                final email = _emailController.text.trim();
                final pass = _passwordController.text;
                if (email.isEmpty || pass.isEmpty) {
                  _showMessage('Vui lòng nhập đầy đủ Email và Mật khẩu!');
                } else {
                  _showMessage('Email: $email | Mật khẩu: ${'*' * pass.length}');
                }
              },
            ),
            const Divider(height: 32),

            const Text(
              '4. Thẻ thông tin nhóm',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            GroupCard(
              groupName: 'Đi Du Lịch Đà Lạt 2026',
              memberCount: 5,
              totalExpense: 4500000,
              userBalance: 250000,
              onTap: () => _showMessage('Đã mở nhóm: Đi Du Lịch Đà Lạt 2026'),
            ),
            GroupCard(
              groupName: 'Nhóm Tiền Trọ Thằng Huy',
              memberCount: 3,
              totalExpense: 3000000,
              userBalance: -150000,
              onTap: () => _showMessage('Đã mở nhóm: Nhóm Tiền Trọ Thằng Huy'),
            ),
            const Divider(height: 32),

            const Text(
              '5. Thẻ khoản chi tiêu',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            ExpenseCard(
              title: 'Ăn tối lẩu nướng BBQs',
              amount: 650000,
              paidBy: 'Huy',
              date: '01/12/2026',
              category: 'Ăn uống',
              categoryIcon: Icons.restaurant,
              splitMembersCount: 4,
              onTap: () => _showMessage('Đã xem khoản chi: Ăn tối lẩu nướng BBQs'),
            ),
            ExpenseCard(
              title: 'Tiền xăng xe di chuyển',
              amount: 120000,
              paidBy: 'Nam',
              date: '30/11/2026',
              category: 'Di chuyển',
              categoryIcon: Icons.directions_car,
              splitMembersCount: 3,
              onTap: () => _showMessage('Đã xem khoản chi: Tiền xăng xe di chuyển'),
            ),
            const Divider(height: 32),

            const Text(
              '6. Trạng thái đang tải',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const ContainerCard(
              child: LoadingState(message: 'Đang đồng bộ dữ liệu nhóm...'),
            ),
            const Divider(height: 32),

            const Text(
              '7. Trạng thái danh sách trống',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            ContainerCard(
              child: EmptyState(
                title: 'Chưa có khoản chi tiêu nào',
                description: 'Hãy bấm nút bên dưới để thêm khoản chi đầu tiên cho nhóm',
                actionLabel: 'Thêm chi tiêu',
                onAction: () => _showMessage('Đã nhấn nút: Thêm chi tiêu'),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class ContainerCard extends StatelessWidget {
  final Widget child;
  const ContainerCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: child,
    );
  }
}


