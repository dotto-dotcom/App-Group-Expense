import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../features/activity/activity_screen.dart';
import '../features/activity/notification_settings_screen.dart';
import '../features/balances/balance_service.dart';
import '../features/balances/balances_view.dart';
import '../features/balances/mock_data.dart';
import '../features/balances/summary_card.dart';
import '../features/stats/stats_view.dart';
import '../models/activity.dart';
import '../models/expense.dart';
import '../models/settlement.dart';

/// Interactive preview shell for V. Anh's Module C using the 10 sample expenses
/// so every feature (C1-C9) can be tested immediately on a real device.
class ModuleCPreviewHome extends StatefulWidget {
  const ModuleCPreviewHome({super.key});

  @override
  State<ModuleCPreviewHome> createState() => _ModuleCPreviewHomeState();
}

class _ModuleCPreviewHomeState extends State<ModuleCPreviewHome> {
  int _currentTab = 0;

  late final List<Expense> _expenses;
  late final List<Settlement> _settlements;
  late final List<Activity> _activities;

  @override
  void initState() {
    super.initState();
    _expenses = ModuleCMockData.createSampleExpenses();
    _settlements = ModuleCMockData.createSampleSettlements();
    _activities = ModuleCMockData.createSampleActivities();
  }

  void _handleMockSettlementAdded(Settlement settlement) {
    final members = ModuleCMockData.members;
    final fromName = members[settlement.fromUid]?.displayName ?? settlement.fromUid;
    final toName = members[settlement.toUid]?.displayName ?? settlement.toUid;
    setState(() {
      _settlements.insert(0, settlement);
      _activities.insert(
        0,
        Activity(
          id: 'a_${DateTime.now().millisecondsSinceEpoch}',
          type: 'settlement_add',
          actorUid: settlement.createdBy,
          text: '$fromName đã thanh toán ${formatVnd(settlement.amount)} cho $toName',
          refId: settlement.id,
          createdAt: DateTime.now(),
        ),
      );
    });
  }

  void _handleMockSettlementDeleted(Settlement settlement) {
    setState(() {
      _settlements.removeWhere((s) => s.id == settlement.id);
      _activities.insert(
        0,
        Activity(
          id: 'a_${DateTime.now().millisecondsSinceEpoch}',
          type: 'settlement_delete',
          actorUid: ModuleCMockData.currentUid,
          text:
              'V. Anh đã xóa giao dịch thanh toán ${formatVnd(settlement.amount)}',
          refId: settlement.id,
          createdAt: DateTime.now(),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final net = BalanceService.computeNet(
      _expenses,
      _settlements,
      memberIds: ModuleCMockData.members.keys,
    );
    final myNet = net[ModuleCMockData.currentUid] ?? 0;
    final totalReceive = myNet > 0 ? myNet : 0;
    final totalOwe = myNet < 0 ? -myNet : 0;

    final pages = [
      Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.spaceMd,
              AppTheme.spaceMd,
              AppTheme.spaceMd,
              0,
            ),
            child: SummaryCard(
              mockTotalReceive: totalReceive,
              mockTotalOwe: totalOwe,
            ),
          ),
          Expanded(
            child: BalancesView(
              groupId: 'demo_group',
              mockExpenses: _expenses,
              mockSettlements: _settlements,
              mockMembers: ModuleCMockData.members,
              mockCurrentUid: ModuleCMockData.currentUid,
              onMockSettlementAdded: _handleMockSettlementAdded,
              onMockSettlementDeleted: _handleMockSettlementDeleted,
            ),
          ),
        ],
      ),
      StatsView(
        groupId: 'demo_group',
        mockExpenses: _expenses,
        mockMembers: ModuleCMockData.members,
      ),
      ActivityScreen(
        groupId: 'demo_group',
        mockActivities: _activities,
        mockMembers: ModuleCMockData.members,
        showAppBar: false,
      ),
      NotificationSettingsScreen(
        currentTotalOwed: totalOwe,
        showAppBar: false,
      ),
    ];

    const titles = [
      'Số dư',
      'Thống kê',
      'Hoạt động',
      'Cài đặt',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_currentTab]),
      ),
      body: pages[_currentTab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentTab,
        onDestinationSelected: (index) => setState(() => _currentTab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Số dư',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            selectedIcon: Icon(Icons.pie_chart),
            label: 'Thống kê',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Hoạt động',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Cài đặt',
          ),
        ],
      ),
    );
  }
}
