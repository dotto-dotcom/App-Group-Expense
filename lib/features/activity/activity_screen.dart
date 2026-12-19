import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/activity.dart';
import '../../models/app_user.dart';
import '../balances/balance_service.dart';
import 'activity_service.dart';

/// Displays the 50 most recent group activities (C7).
class ActivityScreen extends StatefulWidget {
  final String groupId;
  final ActivityService? activityService;
  final BalanceService? balanceService;

  /// Optional mock data overrides for standalone preview.
  final List<Activity>? mockActivities;
  final Map<String, AppUser>? mockMembers;
  final bool showAppBar;

  const ActivityScreen({
    super.key,
    required this.groupId,
    this.activityService,
    this.balanceService,
    this.mockActivities,
    this.mockMembers,
    this.showAppBar = true,
  });

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  late final ActivityService _activityService;
  late final BalanceService _balanceService;
  Future<Map<String, AppUser>>? _membersFuture;

  bool get _isMockMode => widget.mockActivities != null;

  @override
  void initState() {
    super.initState();
    _activityService = widget.activityService ?? ActivityService.instance;
    _balanceService = widget.balanceService ?? BalanceService.instance;
    if (!_isMockMode) {
      _membersFuture = _balanceService.fetchMembers(widget.groupId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = _isMockMode
        ? _buildList(
            context,
            activities: widget.mockActivities!,
            members: widget.mockMembers ?? const {},
          )
        : FutureBuilder<Map<String, AppUser>>(
            future: _membersFuture,
            builder: (context, membersSnap) {
              final members = membersSnap.data ?? const <String, AppUser>{};
              return StreamBuilder<List<Activity>>(
                stream: _activityService.watchActivities(widget.groupId),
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
                            const Text('Không tải được danh sách hoạt động.'),
                          ],
                        ),
                      ),
                    );
                  }

                  return _buildList(
                    context,
                    activities: snapshot.data ?? const [],
                    members: members,
                  );
                },
              );
            },
          );

    if (!widget.showAppBar) return body;

    return Scaffold(
      appBar: AppBar(title: const Text('Hoạt động')),
      body: body,
    );
  }

  Widget _buildList(
    BuildContext context, {
    required List<Activity> activities,
    required Map<String, AppUser> members,
  }) {
    if (activities.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.notifications_none_outlined,
                size: 56,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: AppTheme.spaceMd),
              Text(
                'Chưa có hoạt động nào trong nhóm.',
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
      itemCount: activities.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = activities[index];
        final actor = members[item.actorUid];
        final timeLabel = item.createdAt != null
            ? formatRelativeTime(item.createdAt!)
            : 'Vừa xong';

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            vertical: AppTheme.spaceXs,
            horizontal: AppTheme.spaceSm,
          ),
          leading: _buildAvatar(context, actor, item.type),
          title: Text(item.text),
          subtitle: Text(
            timeLabel,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        );
      },
    );
  }

  Widget _buildAvatar(BuildContext context, AppUser? user, String type) {
    final base64Str = user?.avatarBase64;
    if (base64Str != null && base64Str.isNotEmpty) {
      try {
        return CircleAvatar(
          backgroundImage: MemoryImage(base64Decode(base64Str)),
        );
      } catch (_) {
        // Fall through to initials/icon
      }
    }

    if (user != null) {
      return CircleAvatar(child: Text(user.initial));
    }

    final IconData icon;
    if (type.startsWith('settlement')) {
      icon = Icons.payments_outlined;
    } else if (type.startsWith('expense')) {
      icon = Icons.receipt_long_outlined;
    } else {
      icon = Icons.history;
    }
    return CircleAvatar(child: Icon(icon, size: 20));
  }
}
