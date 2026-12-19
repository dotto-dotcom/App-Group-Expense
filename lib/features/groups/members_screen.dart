import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/app_user.dart';
import '../../models/group.dart';
import '../auth/user_avatar.dart';
import 'group_service.dart';

class MembersScreen extends StatefulWidget {
  final String groupId;
  final GroupService? groupService;

  const MembersScreen({super.key, required this.groupId, this.groupService});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  late final GroupService _service;
  late final Stream<Group?> _groupStream;
  Future<Map<String, AppUser>>? _membersFuture;
  String _membersKey = '';
  bool _busy = false;

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _service = widget.groupService ?? GroupService.instance;
    _groupStream = _service.watchGroup(widget.groupId);
  }

  Future<Map<String, AppUser>> _membersFor(Group group) {
    final key = group.memberIds.join(',');
    if (_membersFuture == null || key != _membersKey) {
      _membersKey = key;
      _membersFuture = _service.members(widget.groupId);
    }
    return _membersFuture!;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<bool> _confirm(String title, String content, String action) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _copyCode(Group group) async {
    await Clipboard.setData(ClipboardData(text: group.inviteCode));
    if (!mounted) return;
    _showMessage('Đã sao chép mã ${group.inviteCode}');
  }

  Future<void> _copyInviteMessage(Group group) async {
    await Clipboard.setData(
      ClipboardData(text: GroupService.inviteMessage(group)),
    );
    if (!mounted) return;
    _showMessage('Đã sao chép đường dẫn mời, dán vào Zalo/Messenger để gửi');
  }

  Future<void> _rename(Group group) async {
    final controller = TextEditingController(text: group.name);
    final formKey = GlobalKey<FormState>();
    final newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đổi tên nhóm'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Tên nhóm'),
            validator: GroupService.validateGroupName,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(context).pop(controller.text.trim());
              }
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (newName == null || newName == group.name) return;

    await _run(() async {
      await _service.renameGroup(widget.groupId, newName);
      if (mounted) _showMessage('Đã đổi tên nhóm');
    });
  }

  Future<void> _removeMember(AppUser member) async {
    final ok = await _confirm(
      'Xóa thành viên',
      'Xóa ${member.displayName} khỏi nhóm? Chỉ xóa được khi người này đã thanh toán hết.',
      'Xóa',
    );
    if (!ok) return;

    await _run(() async {
      await _service.removeMember(
        widget.groupId,
        member.uid,
        memberName: member.displayName,
      );
      if (mounted) _showMessage('Đã xóa ${member.displayName} khỏi nhóm');
    });
  }

  Future<void> _leave(Group group) async {
    final isOwner = group.ownerId == _uid;
    final note = isOwner && group.memberIds.length > 1
        ? '\n\nBạn đang là trưởng nhóm, quyền trưởng nhóm sẽ chuyển cho thành viên tiếp theo.'
        : group.memberIds.length == 1
            ? '\n\nBạn là thành viên cuối cùng, nhóm sẽ bị xóa.'
            : '';
    final ok = await _confirm(
      'Rời nhóm',
      'Bạn có chắc muốn rời nhóm ${group.name}?$note',
      'Rời nhóm',
    );
    if (!ok) return;

    await _run(() async {
      final deleted = await _service.leaveGroup(widget.groupId);
      if (!mounted) return;
      _showMessage(deleted ? 'Đã rời và xóa nhóm' : 'Đã rời nhóm ${group.name}');
      context.go('/');
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) _showMessage(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Group?>(
      stream: _groupStream,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final group = snap.data;
        if (group == null || !group.memberIds.contains(_uid)) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(
              child: Text('Bạn không còn là thành viên của nhóm này.'),
            ),
          );
        }

        final isOwner = group.ownerId == _uid;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Thành viên'),
            actions: [
              if (isOwner)
                IconButton(
                  tooltip: 'Đổi tên nhóm',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: _busy ? null : () => _rename(group),
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppTheme.spaceMd),
            children: [
              _InviteCodeCard(
                group: group,
                onCopyCode: () => _copyCode(group),
                onCopyMessage: () => _copyInviteMessage(group),
              ),
              const SizedBox(height: AppTheme.spaceLg),
              Text(
                '${group.memberIds.length} thành viên',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: AppTheme.spaceSm),
              FutureBuilder<Map<String, AppUser>>(
                future: _membersFor(group),
                builder: (context, membersSnap) {
                  if (!membersSnap.hasData) {
                    return membersSnap.hasError
                        ? const Text('Không tải được danh sách thành viên.')
                        : const LinearProgressIndicator();
                  }
                  final members = membersSnap.data!;
                  return Card(
                    child: Column(
                      children: [
                        for (final uid in group.memberIds)
                          _MemberTile(
                            uid: uid,
                            user: members[uid],
                            isOwner: uid == group.ownerId,
                            isMe: uid == _uid,
                            canRemove: isOwner && uid != _uid && !_busy,
                            onRemove: members[uid] == null
                                ? null
                                : () => _removeMember(members[uid]!),
                          ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: AppTheme.spaceLg),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.oweOf(context),
                ),
                onPressed: _busy ? null : () => _leave(group),
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.logout),
                label: const Text('Rời nhóm'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _InviteCodeCard extends StatelessWidget {
  final Group group;
  final VoidCallback onCopyCode;
  final VoidCallback onCopyMessage;

  const _InviteCodeCard({
    required this.group,
    required this.onCopyCode,
    required this.onCopyMessage,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      color: colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMd),
        child: Column(
          children: [
            Text(
              'Mã mời vào nhóm',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                  ),
            ),
            const SizedBox(height: AppTheme.spaceSm),
            SelectableText(
              group.inviteCode,
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 8,
                    color: colorScheme.onPrimaryContainer,
                  ),
            ),
            const SizedBox(height: AppTheme.spaceSm),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: onCopyCode,
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Sao chép mã'),
                ),
                TextButton.icon(
                  onPressed: onCopyMessage,
                  icon: const Icon(Icons.link, size: 18),
                  label: const Text('Sao chép link mời'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  final String uid;
  final AppUser? user;
  final bool isOwner;
  final bool isMe;
  final bool canRemove;
  final VoidCallback? onRemove;

  const _MemberTile({
    required this.uid,
    required this.user,
    required this.isOwner,
    required this.isMe,
    required this.canRemove,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final name = (user?.displayName.trim().isNotEmpty ?? false)
        ? user!.displayName
        : uid;
    final labels = [
      if (isOwner) 'Trưởng nhóm',
      if (isMe) 'Bạn',
    ];

    return ListTile(
      leading: UserAvatar(user: user, fallbackName: name),
      title: Text(name, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [user?.email ?? '', ...labels].where((s) => s.isNotEmpty).join(' • '),
      ),
      trailing: canRemove
          ? IconButton(
              tooltip: 'Xóa khỏi nhóm',
              icon: const Icon(Icons.person_remove_outlined),
              onPressed: onRemove,
            )
          : (isOwner
              ? Icon(Icons.star, color: Theme.of(context).colorScheme.primary)
              : null),
    );
  }
}
