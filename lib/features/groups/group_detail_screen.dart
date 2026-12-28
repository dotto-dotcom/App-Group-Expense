import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/group.dart';
import '../activity/activity_screen.dart';
import '../balances/balances_view.dart';
import '../expenses/expenses_view.dart';
import '../stats/stats_view.dart';
import 'group_service.dart';

class GroupDetailScreen extends StatefulWidget {
  final String groupId;
  final GroupService? groupService;

  const GroupDetailScreen({
    super.key,
    required this.groupId,
    this.groupService,
  });

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  late final Stream<Group?> _groupStream;

  String get groupId => widget.groupId;

  @override
  void initState() {
    super.initState();
    _groupStream =
        (widget.groupService ?? GroupService.instance).watchGroup(groupId);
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
        if (snap.hasError || group == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(AppTheme.spaceLg),
                child: Text(
                  'Nhóm không tồn tại hoặc bạn không còn là thành viên.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        return DefaultTabController(
          length: 4,
          child: Scaffold(
            appBar: AppBar(
              title: Text(group.name, overflow: TextOverflow.ellipsis),
              actions: [
                IconButton(
                  tooltip: 'Thành viên & mã mời',
                  icon: const Icon(Icons.group_outlined),
                  onPressed: () => context.push('/groups/$groupId/members'),
                ),
              ],
              bottom: const TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  Tab(text: 'Chi tiêu'),
                  Tab(text: 'Số dư'),
                  Tab(text: 'Thống kê'),
                  Tab(text: 'Hoạt động'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                ExpensesView(groupId: groupId),
                BalancesView(groupId: groupId),
                StatsView(groupId: groupId),
                ActivityScreen(groupId: groupId, showAppBar: false),
              ],
            ),
          ),
        );
      },
    );
  }
}
