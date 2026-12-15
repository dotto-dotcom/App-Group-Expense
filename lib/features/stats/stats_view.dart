import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/app_user.dart';
import '../../models/expense.dart';
import '../balances/balance_service.dart';

enum StatsPeriod {
  thisMonth('Tháng này'),
  threeMonths('3 tháng'),
  all('Tất cả');

  final String label;
  const StatsPeriod(this.label);
}

/// Tab 3 of Group Detail: Expense statistics (C5).
///
/// Includes period filter (`Tháng này` / `3 tháng` / `Tất cả`), category
/// `PieChart` with legend, monthly `BarChart` (`MM/yy`), and per-member `BarChart`.
class StatsView extends StatefulWidget {
  final String groupId;
  final BalanceService? balanceService;

  /// Optional mock overrides for standalone preview.
  final List<Expense>? mockExpenses;
  final Map<String, AppUser>? mockMembers;

  const StatsView({
    super.key,
    required this.groupId,
    this.balanceService,
    this.mockExpenses,
    this.mockMembers,
  });

  @override
  State<StatsView> createState() => _StatsViewState();
}

class _StatsViewState extends State<StatsView> {
  static const Map<String, Color> _categoryColors = {
    'Ăn uống': Color(0xFFEF6C00),
    'Di chuyển': Color(0xFF1E88E5),
    'Nhà ở': Color(0xFF00897B),
    'Mua sắm': Color(0xFF8E24AA),
    'Giải trí': Color(0xFFD81B60),
    'Khác': Color(0xFF546E7A),
  };

  late final BalanceService _service;
  Future<Map<String, AppUser>>? _membersFuture;
  StatsPeriod _selectedPeriod = StatsPeriod.all;

  bool get _isMockMode => widget.mockExpenses != null;

  @override
  void initState() {
    super.initState();
    _service = widget.balanceService ?? BalanceService.instance;
    if (!_isMockMode) {
      _membersFuture = _service.fetchMembers(widget.groupId);
    }
  }

  @override
  void didUpdateWidget(covariant StatsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isMockMode && oldWidget.groupId != widget.groupId) {
      _membersFuture = _service.fetchMembers(widget.groupId);
    }
  }

  List<Expense> _filterByPeriod(List<Expense> expenses) {
    final now = DateTime.now();
    switch (_selectedPeriod) {
      case StatsPeriod.thisMonth:
        return expenses
            .where((e) => e.date.year == now.year && e.date.month == now.month)
            .toList();
      case StatsPeriod.threeMonths:
        final cutoff = DateTime(now.year, now.month - 2, 1);
        return expenses.where((e) => !e.date.isBefore(cutoff)).toList();
      case StatsPeriod.all:
        return expenses;
    }
  }

  Color _colorForCategory(String category) {
    return _categoryColors[category] ?? const Color(0xFF78909C);
  }

  String _nameOf(String uid, Map<String, AppUser> members) {
    final user = members[uid];
    if (user != null && user.displayName.trim().isNotEmpty) {
      return user.displayName;
    }
    return uid;
  }

  @override
  Widget build(BuildContext context) {
    if (_isMockMode) {
      return _buildContent(
        context,
        allExpenses: widget.mockExpenses!,
        members: widget.mockMembers ?? const {},
      );
    }

    return FutureBuilder<Map<String, AppUser>>(
      future: _membersFuture,
      builder: (context, membersSnap) {
        if (membersSnap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final members = membersSnap.data ?? const <String, AppUser>{};

        return StreamBuilder<List<Expense>>(
          stream: _service.watchExpenses(widget.groupId),
          builder: (context, expensesSnap) {
            if (expensesSnap.connectionState == ConnectionState.waiting &&
                !expensesSnap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (expensesSnap.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.spaceLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 48,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(height: AppTheme.spaceMd),
                      const Text('Không tải được dữ liệu thống kê.'),
                    ],
                  ),
                ),
              );
            }

            return _buildContent(
              context,
              allExpenses: expensesSnap.data ?? const [],
              members: members,
            );
          },
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required List<Expense> allExpenses,
    required Map<String, AppUser> members,
  }) {
    final filtered = _filterByPeriod(allExpenses);
    final totalSpent = filtered.fold<int>(0, (sum, e) => sum + e.amount);

    return ListView(
      padding: const EdgeInsets.all(AppTheme.spaceMd),
      children: [
        // Period filter
        SegmentedButton<StatsPeriod>(
          segments: StatsPeriod.values
              .map(
                (p) => ButtonSegment<StatsPeriod>(
                  value: p,
                  label: Text(p.label),
                ),
              )
              .toList(),
          selected: {_selectedPeriod},
          onSelectionChanged: (selection) {
            setState(() => _selectedPeriod = selection.first);
          },
        ),
        const SizedBox(height: AppTheme.spaceMd),

        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Column(
              children: [
                Icon(
                  Icons.bar_chart_outlined,
                  size: 56,
                  color: Theme.of(context).colorScheme.outline,
                ),
                const SizedBox(height: AppTheme.spaceMd),
                Text(
                  'Chưa có khoản chi nào trong khoảng thời gian này.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          )
        else ...[
          // Total spending summary banner
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spaceMd),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Tổng chi tiêu (${filtered.length} khoản)',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                  ),
                  Text(
                    formatVnd(totalSpent),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppTheme.spaceLg),

          // 1. Category PieChart
          _buildCategoryPieCard(context, filtered, totalSpent),
          const SizedBox(height: AppTheme.spaceLg),

          // 2. Monthly BarChart
          _buildMonthlyBarCard(context, filtered),
          const SizedBox(height: AppTheme.spaceLg),

          // 3. Per-member BarChart
          _buildMemberBarCard(context, filtered, members),
        ],
      ],
    );
  }

  Widget _buildCategoryPieCard(
    BuildContext context,
    List<Expense> expenses,
    int totalSpent,
  ) {
    final byCategory = <String, int>{};
    for (final e in expenses) {
      byCategory[e.category] = (byCategory[e.category] ?? 0) + e.amount;
    }
    final entries = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chi tiêu theo danh mục',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: AppTheme.spaceMd),
            SizedBox(
              height: 200,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 42,
                  sections: entries.map((entry) {
                    final percent = totalSpent > 0
                        ? (entry.value / totalSpent * 100)
                        : 0.0;
                    return PieChartSectionData(
                      value: entry.value.toDouble(),
                      color: _colorForCategory(entry.key),
                      radius: 54,
                      title: percent >= 8 ? '${percent.round()}%' : '',
                      titleStyle: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: AppTheme.spaceMd),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: entries.map((entry) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: _colorForCategory(entry.key),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${entry.key}: ${formatCompactVnd(entry.value)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthlyBarCard(BuildContext context, List<Expense> expenses) {
    final byMonth = <DateTime, int>{};
    for (final e in expenses) {
      final key = DateTime(e.date.year, e.date.month);
      byMonth[key] = (byMonth[key] ?? 0) + e.amount;
    }
    final entries = byMonth.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    final maxAmount =
        entries.fold<int>(0, (prev, e) => max(prev, e.value)).toDouble();
    final maxY = maxAmount <= 0 ? 100000.0 : maxAmount * 1.2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chi tiêu theo tháng',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: AppTheme.spaceMd),
            SizedBox(
              height: 220,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  gridData: const FlGridData(
                    show: true,
                    drawVerticalLine: false,
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 56,
                        getTitlesWidget: (value, meta) {
                          if (value == 0) {
                            return const Text(
                              '0',
                              style: TextStyle(fontSize: 11),
                            );
                          }
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(
                              formatCompactVnd(value.round()),
                              style: const TextStyle(fontSize: 11),
                              textAlign: TextAlign.right,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= entries.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              formatMonthYear(entries[index].key),
                              style: const TextStyle(fontSize: 11),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(entries.length, (i) {
                    return BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: entries[i].value.toDouble(),
                          color: Theme.of(context).colorScheme.primary,
                          width: 22,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMemberBarCard(
    BuildContext context,
    List<Expense> expenses,
    Map<String, AppUser> members,
  ) {
    final byMember = <String, int>{};
    for (final e in expenses) {
      byMember[e.paidBy] = (byMember[e.paidBy] ?? 0) + e.amount;
    }
    final entries = byMember.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final maxAmount =
        entries.fold<int>(0, (prev, e) => max(prev, e.value)).toDouble();
    final maxY = maxAmount <= 0 ? 100000.0 : maxAmount * 1.2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Số tiền mỗi thành viên đã trả',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: AppTheme.spaceMd),
            SizedBox(
              height: 220,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  gridData: const FlGridData(
                    show: true,
                    drawVerticalLine: false,
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 56,
                        getTitlesWidget: (value, meta) {
                          if (value == 0) {
                            return const Text(
                              '0',
                              style: TextStyle(fontSize: 11),
                            );
                          }
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(
                              formatCompactVnd(value.round()),
                              style: const TextStyle(fontSize: 11),
                              textAlign: TextAlign.right,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= entries.length) {
                            return const SizedBox.shrink();
                          }
                          final name = _nameOf(entries[index].key, members);
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              name,
                              style: const TextStyle(fontSize: 11),
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(entries.length, (i) {
                    return BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: entries[i].value.toDouble(),
                          color: Theme.of(context).colorScheme.tertiary,
                          width: 24,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
