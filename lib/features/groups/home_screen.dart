import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/group.dart';
import '../activity/notification_service.dart';
import '../balances/summary_card.dart';
import 'group_service.dart';

class HomeScreen extends StatefulWidget {
  final GroupService? groupService;

  const HomeScreen({super.key, this.groupService});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final GroupService _service;
  late final Stream<List<Group>> _groupsStream;
  String _listenedKey = '';

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _service = widget.groupService ?? GroupService.instance;
    _groupsStream = _service.watchUserGroups(_uid);
  }

  void _syncExpenseNotifications(List<Group> groups) {
    final ids = groups.map((g) => g.id).toList()..sort();
    final key = ids.join(',');
    if (key == _listenedKey) return;
    _listenedKey = key;
    NotificationService.instance.listenNewExpenses(
      groupIds: ids,
      currentUid: _uid,
    );
  }

  Future<void> _showAddMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.group_add_outlined),
              title: const Text('Tạo nhóm mới'),
              onTap: () => Navigator.of(context).pop('create'),
            ),
            ListTile(
              leading: const Icon(Icons.login),
              title: const Text('Tham gia bằng mã mời'),
              onTap: () => Navigator.of(context).pop('join'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    context.push(choice == 'create' ? '/groups/create' : '/groups/join');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nhóm của tôi'),
        actions: [
          IconButton(
            tooltip: 'Tài khoản',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => context.push('/profile'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddMenu,
        icon: const Icon(Icons.add),
        label: const Text('Nhóm'),
      ),
      body: StreamBuilder<List<Group>>(
        stream: _groupsStream,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting &&
              !snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.spaceLg),
                child: Text(
                  'Không tải được danh sách nhóm.\n${snap.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final groups = snap.data ?? const <Group>[];
          _syncExpenseNotifications(groups);

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.spaceMd,
              AppTheme.spaceMd,
              AppTheme.spaceMd,
              96,
            ),
            children: [
              const SummaryCard(),
              const SizedBox(height: AppTheme.spaceLg),
              if (groups.isEmpty)
                const _EmptyGroups()
              else
                for (final group in groups) ...[
                  _GroupTile(group: group, currentUid: _uid),
                  const SizedBox(height: AppTheme.spaceSm),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _GroupTile extends StatelessWidget {
  final Group group;
  final String currentUid;

  const _GroupTile({required this.group, required this.currentUid});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isOwner = group.ownerId == currentUid;
    final created =
        group.createdAt != null ? ' • Tạo ${formatDate(group.createdAt!)}' : '';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spaceMd,
          vertical: AppTheme.spaceXs,
        ),
        leading: CircleAvatar(
          backgroundColor: colorScheme.primaryContainer,
          child: Text(
            group.name.isNotEmpty ? group.name[0].toUpperCase() : '?',
            style: TextStyle(
              color: colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(
          group.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text('${group.memberIds.length} thành viên$created'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isOwner)
              Padding(
                padding: const EdgeInsets.only(right: AppTheme.spaceXs),
                child: Icon(Icons.star, size: 18, color: colorScheme.primary),
              ),
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: () => context.push('/groups/${group.id}'),
      ),
    );
  }
}

class _EmptyGroups extends StatelessWidget {
  const _EmptyGroups();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceLg),
      child: Column(
        children: [
          Icon(Icons.groups_outlined, size: 64, color: colorScheme.outline),
          const SizedBox(height: AppTheme.spaceMd),
          Text(
            'Bạn chưa có nhóm nào.\nTạo nhóm mới hoặc nhập mã mời của bạn bè.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}
