import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/app_user.dart';
import '../../models/expense.dart';
import '../../models/settlement.dart';
import 'balance_service.dart';
import 'settle_screen.dart';
import 'settlement_history_screen.dart';

/// Tab 2 of Group Detail: Group net balances (C1) & Simplified debts (C2).
class BalancesView extends StatefulWidget {
  final String groupId;
  final BalanceService? balanceService;

  /// Optional mock/in-memory overrides so Module C can be previewed before
  /// Module A & B are merged.
  final List<Expense>? mockExpenses;
  final List<Settlement>? mockSettlements;
  final Map<String, AppUser>? mockMembers;
  final String? mockCurrentUid;
  final void Function(Settlement settlement)? onMockSettlementAdded;
  final void Function(Settlement settlement)? onMockSettlementDeleted;

  const BalancesView({
    super.key,
    required this.groupId,
    this.balanceService,
    this.mockExpenses,
    this.mockSettlements,
    this.mockMembers,
    this.mockCurrentUid,
    this.onMockSettlementAdded,
    this.onMockSettlementDeleted,
  });

  @override
  State<BalancesView> createState() => _BalancesViewState();
}

class _BalancesViewState extends State<BalancesView> {
  late final BalanceService _service;
  Future<Map<String, AppUser>>? _membersFuture;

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
  void didUpdateWidget(covariant BalancesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isMockMode && oldWidget.groupId != widget.groupId) {
      _membersFuture = _service.fetchMembers(widget.groupId);
    }
  }

  void _retryLoad() {
    if (!_isMockMode) {
      setState(() {
        _membersFuture = _service.fetchMembers(widget.groupId);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isMockMode) {
      return _buildContent(
        context,
        expenses: widget.mockExpenses!,
        settlements: widget.mockSettlements ?? const [],
        members: widget.mockMembers ?? const {},
      );
    }

    return FutureBuilder<Map<String, AppUser>>(
      future: _membersFuture,
      builder: (context, membersSnap) {
        if (membersSnap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (membersSnap.hasError) {
          return _ErrorView(
            message: 'Không tải được danh sách thành viên.',
            onRetry: _retryLoad,
          );
        }

        final members = membersSnap.data ?? const <String, AppUser>{};

        // Nested StreamBuilders per C1 specification: expenses + settlements
        return StreamBuilder<List<Expense>>(
          stream: _service.watchExpenses(widget.groupId),
          builder: (context, expensesSnap) {
            if (expensesSnap.connectionState == ConnectionState.waiting &&
                !expensesSnap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (expensesSnap.hasError) {
              return _ErrorView(
                message: 'Không tải được danh sách khoản chi.',
                onRetry: _retryLoad,
              );
            }

            return StreamBuilder<List<Settlement>>(
              stream: _service.watchSettlements(widget.groupId),
              builder: (context, settlementsSnap) {
                if (settlementsSnap.connectionState ==
                        ConnectionState.waiting &&
                    !settlementsSnap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (settlementsSnap.hasError) {
                  return _ErrorView(
                    message: 'Không tải được lịch sử thanh toán.',
                    onRetry: _retryLoad,
                  );
                }

                return _buildContent(
                  context,
                  expenses: expensesSnap.data ?? const [],
                  settlements: settlementsSnap.data ?? const [],
                  members: members,
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required List<Expense> expenses,
    required List<Settlement> settlements,
    required Map<String, AppUser> members,
  }) {
    if (expenses.isEmpty && settlements.isEmpty) {
      return const _EmptyView(
        icon: Icons.account_balance_wallet_outlined,
        message: 'Chưa có khoản chi nào.\nThêm chi tiêu để xem số dư của nhóm.',
      );
    }

    final netMap = BalanceService.computeNet(
      expenses,
      settlements,
      memberIds: members.keys,
    );
    final transfers = BalanceService.simplifyDebts(netMap);
    final sortedEntries = netMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final colorScheme = Theme.of(context).colorScheme;
    final receiveColor = AppTheme.receiveOf(context);
    final oweColor = AppTheme.oweOf(context);

    return ListView(
      padding: const EdgeInsets.all(AppTheme.spaceMd),
      children: [
        // Section 1: C1 - Group net balances
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Số dư thành viên',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            TextButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SettlementHistoryScreen(
                      groupId: widget.groupId,
                      members: members,
                      balanceService: _service,
                      mockSettlements: widget.mockSettlements,
                      mockCurrentUid: widget.mockCurrentUid,
                      onMockDeleted: widget.onMockSettlementDeleted,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.history, size: 18),
              label: const Text('Lịch sử'),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.spaceSm),
        Card(
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: sortedEntries.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final entry = sortedEntries[index];
              final user = members[entry.key];
              final name = _nameOf(entry.key, members);
              final balance = entry.value;

              final String statusLabel;
              final Color amountColor;
              if (balance > 0) {
                statusLabel = 'Được nhận';
                amountColor = receiveColor;
              } else if (balance < 0) {
                statusLabel = 'Còn nợ';
                amountColor = oweColor;
              } else {
                statusLabel = 'Đã cân bằng';
                amountColor = colorScheme.onSurfaceVariant;
              }

              return ListTile(
                leading: _MemberAvatar(user: user, fallbackName: name),
                title: Text(
                  name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(statusLabel),
                trailing: Text(
                  formatVndSigned(balance),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: amountColor,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppTheme.spaceLg),

        // Section 2: C2 - Simplified debts
        Text(
          'Gợi ý thanh toán (${transfers.length} lượt)',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: AppTheme.spaceSm),
        if (transfers.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spaceLg),
              child: Column(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 40,
                    color: receiveColor,
                  ),
                  const SizedBox(height: AppTheme.spaceSm),
                  const Text(
                    'Mọi người trong nhóm đã thanh toán xong!',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else
          Card(
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: transfers.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final transfer = transfers[index];
                final fromName = _nameOf(transfer.fromUid, members);
                final toName = _nameOf(transfer.toUid, members);

                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: colorScheme.primaryContainer,
                    child: Icon(
                      Icons.swap_horiz,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  title: Text(
                    '$fromName trả $toName',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Chạm để ghi nhận thanh toán'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatVnd(transfer.amount),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: oweColor,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => _openSettleScreen(
                    context,
                    transfer: transfer,
                    fromName: fromName,
                    toName: toName,
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Future<void> _openSettleScreen(
    BuildContext context, {
    required DebtTransfer transfer,
    required String fromName,
    required String toName,
  }) async {
    final currentUid =
        widget.mockCurrentUid ?? FirebaseAuth.instance.currentUser?.uid ?? '';
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettleScreen(
          groupId: widget.groupId,
          fromUid: transfer.fromUid,
          toUid: transfer.toUid,
          fromName: fromName,
          toName: toName,
          suggestedAmount: transfer.amount,
          balanceService: _service,
          onSaveMock: _isMockMode
              ? (amount, note) {
                  widget.onMockSettlementAdded?.call(
                    Settlement(
                      id: 's_${DateTime.now().millisecondsSinceEpoch}',
                      fromUid: transfer.fromUid,
                      toUid: transfer.toUid,
                      amount: amount,
                      note: note,
                      createdBy: currentUid,
                      createdAt: DateTime.now(),
                    ),
                  );
                }
              : null,
        ),
      ),
    );
  }

  String _nameOf(String uid, Map<String, AppUser> members) {
    final user = members[uid];
    if (user != null && user.displayName.trim().isNotEmpty) {
      return user.displayName;
    }
    return uid;
  }
}

class _MemberAvatar extends StatelessWidget {
  final AppUser? user;
  final String fallbackName;

  const _MemberAvatar({required this.user, required this.fallbackName});

  @override
  Widget build(BuildContext context) {
    final base64Str = user?.avatarBase64;
    if (base64Str != null && base64Str.isNotEmpty) {
      try {
        return CircleAvatar(
          backgroundImage: MemoryImage(base64Decode(base64Str)),
        );
      } catch (_) {
        // Fall through to initials avatar
      }
    }
    final initial = user?.initial ??
        (fallbackName.isNotEmpty ? fallbackName[0].toUpperCase() : '?');
    return CircleAvatar(child: Text(initial));
  }
}

class _EmptyView extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyView({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: colorScheme.outline),
            const SizedBox(height: AppTheme.spaceMd),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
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
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: AppTheme.spaceMd),
            FilledButton.tonalIcon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}
