import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'group_service.dart';

class JoinGroupScreen extends StatefulWidget {
  final GroupService? groupService;

  const JoinGroupScreen({super.key, this.groupService});

  @override
  State<JoinGroupScreen> createState() => _JoinGroupScreenState();
}

class _JoinGroupScreenState extends State<JoinGroupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  late final GroupService _service;
  bool _joining = false;

  @override
  void initState() {
    super.initState();
    _service = widget.groupService ?? GroupService.instance;
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _pasteCode() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = GroupService.normalizeInviteCode(data?.text ?? '');
    if (text.isEmpty) return;
    _codeController.text = text.length > GroupService.inviteCodeLength
        ? text.substring(0, GroupService.inviteCodeLength)
        : text;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() => _joining = true);
    try {
      final group = await _service.joinByCode(_codeController.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã vào nhóm ${group.name}')),
      );
      context.pushReplacement('/groups/${group.id}');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tham gia nhóm')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppTheme.spaceMd),
          children: [
            Text(
              'Nhập mã mời mà trưởng nhóm gửi cho bạn.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppTheme.spaceMd),
            TextFormField(
              controller: _codeController,
              autofocus: true,
              textAlign: TextAlign.center,
              textCapitalization: TextCapitalization.characters,
              maxLength: GroupService.inviteCodeLength,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    letterSpacing: 6,
                    fontWeight: FontWeight.bold,
                  ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                _UpperCaseFormatter(),
              ],
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Mã mời',
                counterText: '',
                suffixIcon: IconButton(
                  tooltip: 'Dán',
                  icon: const Icon(Icons.content_paste),
                  onPressed: _pasteCode,
                ),
              ),
              validator: (value) {
                final code = GroupService.normalizeInviteCode(value ?? '');
                return GroupService.isValidInviteCode(code)
                    ? null
                    : 'Mã mời gồm 6 ký tự chữ và số';
              },
            ),
            const SizedBox(height: AppTheme.spaceLg),
            FilledButton.icon(
              onPressed: _joining ? null : _submit,
              icon: _joining
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.login),
              label: Text(_joining ? 'Đang tham gia...' : 'Tham gia'),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}
