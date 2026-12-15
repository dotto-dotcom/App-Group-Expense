import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import 'notification_service.dart';

/// Settings screen for Notifications (C6) and Light/Dark Theme (C9).
class NotificationSettingsScreen extends StatefulWidget {
  /// Total amount the current user currently owes across groups, used to
  /// populate the daily debt reminder notification message.
  final int currentTotalOwed;
  final bool showAppBar;

  const NotificationSettingsScreen({
    super.key,
    this.currentTotalOwed = 0,
    this.showAppBar = true,
  });

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  final NotificationService _notif = NotificationService.instance;

  bool _loading = true;
  bool _expenseNotifEnabled = true;
  bool _dailyReminderEnabled = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 20, minute: 0);

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final expenseEnabled = await _notif.isExpenseNotifEnabled();
    final dailyEnabled = await _notif.isDailyReminderEnabled();
    final time = await _notif.getReminderTime();
    if (!mounted) return;
    setState(() {
      _expenseNotifEnabled = expenseEnabled;
      _dailyReminderEnabled = dailyEnabled;
      _reminderTime = time;
      _loading = false;
    });
  }

  Future<void> _toggleExpenseNotif(bool value) async {
    setState(() => _expenseNotifEnabled = value);
    await _notif.setExpenseNotifEnabled(value);
  }

  Future<void> _toggleDailyReminder(bool value) async {
    setState(() => _dailyReminderEnabled = value);
    await _notif.setDailyReminderEnabled(value);
    if (value) {
      await _notif.scheduleDailyDebtReminder(
        time: _reminderTime,
        totalOwed: widget.currentTotalOwed,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.currentTotalOwed > 0
                ? 'Đã đặt nhắc nợ hằng ngày lúc ${_formatTime(_reminderTime)}'
                : 'Đã bật nhắc nợ. Bạn sẽ được nhắc khi có khoản nợ mới.',
          ),
        ),
      );
    }
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (picked == null) return;

    setState(() => _reminderTime = picked);
    await _notif.setReminderTime(picked);

    if (_dailyReminderEnabled) {
      await _notif.scheduleDailyDebtReminder(
        time: picked,
        totalOwed: widget.currentTotalOwed,
      );
    }
  }

  String _formatTime(TimeOfDay time) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final themeController = context.watch<ThemeController>();

    final body = _loading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(AppTheme.spaceMd),
            children: [
              // Section 1: C6 - Notification settings
              Text(
                'Thông báo',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: AppTheme.spaceSm),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.receipt_long_outlined),
                      title: const Text('Thông báo khoản chi mới'),
                      subtitle: const Text(
                        'Báo khi thành viên khác thêm khoản chi có phần của bạn (khi app đang mở hoặc chạy nền)',
                      ),
                      value: _expenseNotifEnabled,
                      onChanged: _toggleExpenseNotif,
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.alarm_outlined),
                      title: const Text('Nhắc nợ hằng ngày'),
                      subtitle: Text(
                        widget.currentTotalOwed > 0
                            ? 'Hiện đang nợ ${formatVnd(widget.currentTotalOwed)}'
                            : 'Hiện bạn không có khoản nợ nào',
                      ),
                      value: _dailyReminderEnabled,
                      onChanged: _toggleDailyReminder,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      enabled: _dailyReminderEnabled,
                      leading: const Icon(Icons.schedule_outlined),
                      title: const Text('Giờ nhắc hằng ngày'),
                      subtitle: const Text('Múi giờ Việt Nam (Asia/Ho_Chi_Minh)'),
                      trailing: Chip(
                        label: Text(_formatTime(_reminderTime)),
                      ),
                      onTap: _dailyReminderEnabled ? _pickReminderTime : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTheme.spaceLg),

              // Section 2: C9 - Light / Dark mode
              Text(
                'Giao diện',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: AppTheme.spaceSm),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.spaceMd),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Chế độ hiển thị'),
                      const SizedBox(height: AppTheme.spaceSm),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.light,
                              icon: Icon(Icons.light_mode_outlined),
                              label: Text('Sáng'),
                            ),
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.dark,
                              icon: Icon(Icons.dark_mode_outlined),
                              label: Text('Tối'),
                            ),
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.system,
                              icon: Icon(Icons.brightness_auto_outlined),
                              label: Text('Hệ thống'),
                            ),
                          ],
                          selected: {themeController.mode},
                          onSelectionChanged: (selection) {
                            themeController.setThemeMode(selection.first);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );

    if (!widget.showAppBar) return body;

    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt thông báo & Giao diện')),
      body: body,
    );
  }
}
