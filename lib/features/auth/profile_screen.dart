import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/app_user.dart';
import '../activity/notification_service.dart';
import 'auth_service.dart';
import 'user_avatar.dart';
import 'user_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  bool _nameLoaded = false;
  bool _saving = false;

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _saveName() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() => _saving = true);
    try {
      await UserService.instance.updateProfile(
        displayName: _nameController.text,
      );
      if (!mounted) return;
      _showMessage('Đã cập nhật tên hiển thị');
    } catch (e) {
      if (!mounted) return;
      _showMessage('Lỗi khi lưu: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changeAvatar(AppUser? user) async {
    final hasAvatar = (user?.avatarBase64 ?? '').isNotEmpty;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn ảnh từ thư viện'),
              onTap: () => Navigator.of(context).pop('gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Chụp ảnh'),
              onTap: () => Navigator.of(context).pop('camera'),
            ),
            if (hasAvatar)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Xóa ảnh đại diện'),
                onTap: () => Navigator.of(context).pop('remove'),
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;

    try {
      var avatar = '';
      if (action != 'remove') {
        final picked = await ImagePicker().pickImage(
          source:
              action == 'camera' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 256,
          maxHeight: 256,
          imageQuality: 70,
        );
        if (picked == null) return;
        avatar = base64Encode(await picked.readAsBytes());
      }

      setState(() => _saving = true);
      await UserService.instance.updateProfile(
        displayName: _nameController.text.trim().isNotEmpty
            ? _nameController.text
            : (user?.displayName ?? ''),
        avatarBase64: avatar,
      );
      if (!mounted) return;
      _showMessage(
        avatar.isEmpty ? 'Đã xóa ảnh đại diện' : 'Đã cập nhật ảnh đại diện',
      );
    } catch (e) {
      if (!mounted) return;
      _showMessage('Không cập nhật được ảnh: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đăng xuất'),
        content: const Text('Bạn có chắc muốn đăng xuất?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await NotificationService.instance.stopListeningExpenses();
    await AuthService.instance.logout();
  }

  @override
  Widget build(BuildContext context) {
    final email = FirebaseAuth.instance.currentUser?.email ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Tài khoản')),
      body: StreamBuilder<AppUser?>(
        stream: UserService.instance.watchUser(_uid),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting &&
              !snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final user = snap.data;
          if (!_nameLoaded && user != null) {
            _nameController.text = user.displayName;
            _nameLoaded = true;
          }

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppTheme.spaceMd),
              children: [
                Center(
                  child: Stack(
                    children: [
                      UserAvatar(
                        user: user,
                        fallbackName: email,
                        radius: 48,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: IconButton.filled(
                          iconSize: 18,
                          tooltip: 'Đổi ảnh đại diện',
                          onPressed: _saving ? null : () => _changeAvatar(user),
                          icon: const Icon(Icons.camera_alt_outlined),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTheme.spaceSm),
                Text(
                  email,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: AppTheme.spaceLg),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Tên hiển thị',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: AuthValidators.displayName,
                ),
                const SizedBox(height: AppTheme.spaceMd),
                FilledButton.icon(
                  onPressed: _saving ? null : _saveName,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
                  label: const Text('Lưu tên'),
                ),
                const SizedBox(height: AppTheme.spaceLg),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.settings_outlined),
                        title: const Text('Thông báo & giao diện'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/settings'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.logout,
                          color: AppTheme.oweOf(context),
                        ),
                        title: Text(
                          'Đăng xuất',
                          style: TextStyle(color: AppTheme.oweOf(context)),
                        ),
                        onTap: _logout,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
