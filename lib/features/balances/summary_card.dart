import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/group.dart';
import 'balance_service.dart';

/// Personal summary card placed at the top of Hoang's Home screen (C8).
///
/// Aggregates "Bạn được nhận" (sum of positive net balances across all groups)
/// and "Bạn đang nợ" (sum of negative net balances across all groups).
class SummaryCard extends StatelessWidget {
  final String? uid;
  final BalanceService? balanceService;

  /// Optional overrides for standalone preview without Firestore.
  final int? mockTotalReceive;
  final int? mockTotalOwe;

  const SummaryCard({
    super.key,
    this.uid,
    this.balanceService,
    this.mockTotalReceive,
    this.mockTotalOwe,
  });

  @override
  Widget build(BuildContext context) {
    if (mockTotalReceive != null && mockTotalOwe != null) {
      return _SummaryCardContent(
        totalReceive: mockTotalReceive!,
        totalOwe: mockTotalOwe!,
      );
    }

    final currentUid = uid ?? FirebaseAuth.instance.currentUser?.uid ?? '';
    if (currentUid.isEmpty) {
      return const _SummaryCardContent(totalReceive: 0, totalOwe: 0);
    }

    final service = balanceService ?? BalanceService.instance;

    return StreamBuilder<List<Group>>(
      stream: service.watchUserGroups(currentUid),
      builder: (context, groupSnap) {
        if (groupSnap.connectionState == ConnectionState.waiting &&
            !groupSnap.hasData) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(AppTheme.spaceMd),
              child: Center(child: LinearProgressIndicator()),
            ),
          );
        }
        if (groupSnap.hasError) {
          return const _SummaryCardContent(totalReceive: 0, totalOwe: 0);
        }

        final groups = groupSnap.data ?? const [];
        if (groups.isEmpty) {
          return const _SummaryCardContent(totalReceive: 0, totalOwe: 0);
        }

        return FutureBuilder<List<int>>(
          future: Future.wait(
            groups.map((g) => service.netBalance(g.id, currentUid)),
          ),
          builder: (context, balanceSnap) {
            if (balanceSnap.connectionState == ConnectionState.waiting &&
                !balanceSnap.hasData) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(AppTheme.spaceMd),
                  child: Center(child: LinearProgressIndicator()),
                ),
              );
            }

            var totalReceive = 0;
            var totalOwe = 0;
            for (final net in balanceSnap.data ?? const <int>[]) {
              if (net > 0) {
                totalReceive += net;
              } else if (net < 0) {
                totalOwe += -net;
              }
            }

            return _SummaryCardContent(
              totalReceive: totalReceive,
              totalOwe: totalOwe,
            );
          },
        );
      },
    );
  }
}

class _SummaryCardContent extends StatelessWidget {
  final int totalReceive;
  final int totalOwe;

  const _SummaryCardContent({
    required this.totalReceive,
    required this.totalOwe,
  });

  @override
  Widget build(BuildContext context) {
    final receiveColor = AppTheme.receiveOf(context);
    final oweColor = AppTheme.oweOf(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      color: colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMd),
        child: IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.arrow_downward_rounded,
                          size: 16,
                          color: receiveColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Bạn được nhận',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTheme.spaceXs),
                    Text(
                      formatVnd(totalReceive),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: receiveColor,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
              ),
              VerticalDivider(
                width: AppTheme.spaceLg,
                color: colorScheme.outlineVariant,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.arrow_upward_rounded,
                          size: 16,
                          color: oweColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Bạn đang nợ',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTheme.spaceXs),
                    Text(
                      formatVnd(totalOwe),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: oweColor,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
