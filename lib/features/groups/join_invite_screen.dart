import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/group.dart';
import 'group_service.dart';

class JoinInviteScreen extends StatefulWidget {
  final String code;
  final GroupService? groupService;

  const JoinInviteScreen({super.key, required this.code, this.groupService});

  @override
  State<JoinInviteScreen> createState() => _JoinInviteScreenState();
}

class _JoinInviteScreenState extends State<JoinInviteScreen> {
  late final GroupService _service;
  Group? _group;
  String? _error;
  bool _loading = true;
  bool _joining = false;

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  bool get _isMember => _group?.memberIds.contains(_uid) ?? false;

  @override
  void initState() {
    super.initState();
    _service = widget.groupService ?? GroupService.instance;
    _load();
  }

  Future<void> _load() async {
    try {
      final group = await _service.findByInviteCode(widget.code);
      if (!mounted) return;
      setState(() {
        _group = group;
        _error = group == null
            ? 'Lời mời không hợp lệ hoặc nhóm đã bị xóa.'
            : null;
        _loading = false;
      });
      if (group != null && !_isMember) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _askToJoin());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _askToJoin() async {
    final group = _group;
    if (group == null || !mounted) return;

    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.group_add_outlined),
        title: Text('Tham gia nhóm "${group.name}"?'),
        content: Text(
          'Nhóm hiện có ${group.memberIds.length} thành viên. '
          'Sau khi tham gia, bạn sẽ thấy và được chia các khoản chi của nhóm.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Không'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Tham gia'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (accepted == true) {
      await _join();
    } else {
      context.go('/');
    }
  }

  Future<void> _join() async {
    setState(() => _joining = true);
    try {
      final group = await _service.joinByCode(widget.code);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã vào nhóm ${group.name}')),
      );
      context.go('/groups/${group.id}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _joining = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lời mời vào nhóm'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.go('/'),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceLg),
          child: _buildBody(context),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading || _joining) {
      return const CircularProgressIndicator();
    }

    final group = _group;
    if (group == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.link_off,
            size: 56,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: AppTheme.spaceMd),
          Text(_error ?? '', textAlign: TextAlign.center),
          const SizedBox(height: AppTheme.spaceLg),
          FilledButton(
            onPressed: () => context.go('/'),
            child: const Text('Về trang chủ'),
          ),
        ],
      );
    }

    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 36,
          backgroundColor: colorScheme.primaryContainer,
          child: Text(
            group.name.isNotEmpty ? group.name[0].toUpperCase() : '?',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: colorScheme.onPrimaryContainer,
            ),
          ),
        ),
        const SizedBox(height: AppTheme.spaceMd),
        Text(
          group.name,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        Text('${group.memberIds.length} thành viên'),
        const SizedBox(height: AppTheme.spaceLg),
        if (_isMember) ...[
          const Text('Bạn đã ở trong nhóm này.'),
          const SizedBox(height: AppTheme.spaceMd),
          FilledButton(
            onPressed: () => context.go('/groups/${group.id}'),
            child: const Text('Mở nhóm'),
          ),
        ] else ...[
          FilledButton(
            onPressed: _join,
            child: const Text('Tham gia'),
          ),
          const SizedBox(height: AppTheme.spaceSm),
          OutlinedButton(
            onPressed: () => context.go('/'),
            child: const Text('Không'),
          ),
        ],
      ],
    );
  }
}
