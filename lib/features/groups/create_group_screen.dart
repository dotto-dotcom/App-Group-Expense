import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'group_service.dart';

class CreateGroupScreen extends StatefulWidget {
  final GroupService? groupService;

  const CreateGroupScreen({super.key, this.groupService});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  late final GroupService _service;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _service = widget.groupService ?? GroupService.instance;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() => _saving = true);
    try {
      final group = await _service.createGroup(_nameController.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã tạo nhóm ${group.name}')),
      );
      context.pushReplacement('/groups/${group.id}/members');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không tạo được nhóm: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tạo nhóm mới')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppTheme.spaceMd),
          children: [
            TextFormField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Tên nhóm',
                hintText: 'Ví dụ: Phòng 302, Du lịch Đà Lạt',
                prefixIcon: Icon(Icons.groups_outlined),
              ),
              validator: GroupService.validateGroupName,
            ),
            const SizedBox(height: AppTheme.spaceSm),
            Text(
              'Sau khi tạo, bạn sẽ nhận được mã mời 6 ký tự để gửi cho bạn bè.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppTheme.spaceLg),
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(_saving ? 'Đang tạo...' : 'Tạo nhóm'),
            ),
          ],
        ),
      ),
    );
  }
}
