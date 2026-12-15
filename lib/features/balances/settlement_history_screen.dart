import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/app_user.dart';
import '../../models/settlement.dart';
import 'balance_service.dart';

/// Displays the history of settlements for a group (C4).
///
/// Only the user who created a settlement (`createdBy == uid`) sees the delete
/// button, protected by a confirmation dialog.
class SettlementHistoryScreen extends StatefulWidget {
  final String groupId;
  final Map<String, AppUser> members;
  final BalanceService? balanceService;

  /// Optional mock data overrides for standalone preview.
  final List<Settlement>? mockSettlements;
  final String? mockCurrentUid;
  final void Function(Settlement settlement)? onMockDeleted;

  const SettlementHistoryScreen({
    super.key,
    required this.groupId,
    required this.members,
    this.balanceService,
    this.mockSettlements,
    this.mockCurrentUid,
    this.onMockDeleted,
  });

  @override
  State<SettlementHistoryScreen> createState() =>
      _SettlementHistoryScreenState();
}

class _SettlementHistoryScreenState extends State<SettlementHistoryScreen> {
  late final BalanceService _service;
  late List<Settlement> _localMockSettlements;

  bool get _isMockMode => widget.mockSettlements != null;

  @override
  void initState() {
    super.initState();
    _service = widget.balanceService ?? BalanceService.instance;
    _localMockSettlements = List<Settlement>.from(
      widget.mockSettlements ?? const [],
    );
  }

  String get _currentUid =>
      widget.mockCurrentUid ?? FirebaseAuth.instance.currentUser?.uid ?? '';

  String _nameOf(String uid) {
    final user = widget.members[uid];
    if (user != null && user.displayName.trim().isNotEmpty) {
      return user.displayName;
    }
    return uid;
  }

  Future<void> _confirmAndDelete(Settlement settlement) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa giao dịch thanh toán?'),
        content: Text(
          'Bạn có chắc muốn xóa giao dịch ${_nameOf(settlement.fromUid)} → '
          '${_nameOf(settlement.toUid)} (${formatVnd(settlement.amount)})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      if (_isMockMode) {
        setState(() {
          _localMockSettlements.removeWhere((s) => s.id == settlement.id);
        });
        widget.onMockDeleted?.call(settlement);
      } else {
        await _service.deleteSettlement(
          groupId: widget.groupId,
          settlement: settlement,
          actorName: _nameOf(_currentUid),
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã xóa giao dịch thanh toán')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể xóa giao dịch: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch sử thanh toán'),
      ),
      body: _isMockMode
          ? _buildList(_localMockSettlements)
          : StreamBuilder<List<Settlement>>(
              stream: _service.watchSettlements(widget.groupId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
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
                          const Text('Không tải được lịch sử thanh toán.'),
                        ],
                      ),
                    ),
                  );
                }

                return _buildList(snapshot.data ?? const []);
              },
            ),
    );
  }

  Widget _buildList(List<Settlement> settlements) {
    if (settlements.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 56,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: AppTheme.spaceMd),
              Text(
                'Chưa có giao dịch thanh toán nào.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppTheme.spaceMd),
      itemCount: settlements.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppTheme.spaceSm),
      itemBuilder: (context, index) {
        final item = settlements[index];
        final fromName = _nameOf(item.fromUid);
        final toName = _nameOf(item.toUid);
        final canDelete = item.createdBy == _currentUid;
        final dateText =
            item.createdAt != null ? formatDateTime(item.createdAt!) : 'Vừa xong';

        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
              child: Icon(
                Icons.payments_outlined,
                color: Theme.of(context).colorScheme.onSecondaryContainer,
              ),
            ),
            title: Text(
              '$fromName → $toName • ${formatVnd(item.amount)}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dateText),
                if (item.note.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      item.note,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
            trailing: canDelete
                ? IconButton(
                    icon: Icon(
                      Icons.delete_outline,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    tooltip: 'Xóa giao dịch',
                    onPressed: () => _confirmAndDelete(item),
                  )
                : null,
          ),
        );
      },
    );
  }
}
