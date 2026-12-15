import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../core/format.dart';
import '../../models/expense.dart';

/// Handles local notifications for new expenses and daily debt reminders (C6).
///
/// Note for report: Expense notifications run while the app is open or in the
/// background (without Firebase Cloud Functions / Blaze plan).
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'group_expense_channel';
  static const String _channelName = 'Chia tiền nhóm';
  static const String _channelDesc =
      'Thông báo khoản chi mới và nhắc nợ hằng ngày';

  static const int _dailyReminderId = 1001;

  static const String _prefExpenseEnabled = 'notif_expense_enabled';
  static const String _prefDailyEnabled = 'notif_daily_enabled';
  static const String _prefReminderHour = 'notif_reminder_hour';
  static const String _prefReminderMinute = 'notif_reminder_minute';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
      _expenseSubscriptions = [];

  bool _initialized = false;
  DateTime _appOpenedAt = DateTime.now();

  /// Initializes timezone (`Asia/Ho_Chi_Minh`) and notification channels.
  Future<void> init() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    await _plugin.initialize(initSettings);

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    _appOpenedAt = DateTime.now();
    _initialized = true;
  }

  NotificationDetails get _notificationDetails => const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      );

  /// Shows an immediate local notification.
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_initialized) await init();
    await _plugin.show(id, title, body, _notificationDetails);
  }

  /// Listens to `expenses` snapshots for the user's joined groups and shows a
  /// notification when someone else adds an expense that includes [currentUid].
  Future<void> listenNewExpenses({
    required List<String> groupIds,
    required String currentUid,
    FirebaseFirestore? firestore,
  }) async {
    await stopListeningExpenses();

    final enabled = await isExpenseNotifEnabled();
    if (!enabled || groupIds.isEmpty || currentUid.isEmpty) return;

    final db = firestore ?? FirebaseFirestore.instance;
    _appOpenedAt = DateTime.now();

    for (final groupId in groupIds) {
      var isInitialSnapshot = true;
      final sub = db
          .collection('groups')
          .doc(groupId)
          .collection('expenses')
          .snapshots()
          .listen((snapshot) {
        if (isInitialSnapshot) {
          isInitialSnapshot = false;
          return;
        }

        for (final change in snapshot.docChanges) {
          if (change.type != DocumentChangeType.added) continue;
          final data = change.doc.data();
          if (data == null) continue;

          final expense = Expense.fromMap(change.doc.id, data);
          final createdAfterOpen = expense.createdAt == null ||
              expense.createdAt!.isAfter(_appOpenedAt);

          if (expense.createdBy != currentUid &&
              expense.shares.containsKey(currentUid) &&
              createdAfterOpen) {
            final myShare = expense.shares[currentUid] ?? 0;
            show(
              id: change.doc.id.hashCode & 0x7FFFFFFF,
              title: 'Khoản chi mới: ${expense.title}',
              body:
                  'Tổng ${formatVnd(expense.amount)} • Phần của bạn: ${formatVnd(myShare)}',
            );
          }
        }
      });

      _expenseSubscriptions.add(sub);
    }
  }

  Future<void> stopListeningExpenses() async {
    for (final sub in _expenseSubscriptions) {
      await sub.cancel();
    }
    _expenseSubscriptions.clear();
  }

  /// Schedules or cancels the daily debt reminder notification.
  ///
  /// Call again whenever the user's total owed balance changes so the message
  /// stays up to date.
  Future<void> scheduleDailyDebtReminder({
    required TimeOfDay time,
    required int totalOwed,
  }) async {
    if (!_initialized) await init();

    final enabled = await isDailyReminderEnabled();
    if (!enabled || totalOwed <= 0) {
      await _plugin.cancel(_dailyReminderId);
      return;
    }

    final now = tz.TZDateTime.now(tz.local);
    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      _dailyReminderId,
      'Nhắc nhở thanh toán nợ nhóm',
      'Bạn hiện đang còn nợ ${formatVnd(totalOwed)}. Mở ứng dụng để kiểm tra và thanh toán nhé!',
      scheduledDate,
      _notificationDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelDailyDebtReminder() async {
    await _plugin.cancel(_dailyReminderId);
  }

  // ---------------------------------------------------------------------------
  // SharedPreferences persistence
  // ---------------------------------------------------------------------------

  Future<bool> isExpenseNotifEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefExpenseEnabled) ?? true;
  }

  Future<void> setExpenseNotifEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefExpenseEnabled, value);
    if (!value) {
      await stopListeningExpenses();
    }
  }

  Future<bool> isDailyReminderEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefDailyEnabled) ?? false;
  }

  Future<void> setDailyReminderEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefDailyEnabled, value);
    if (!value) {
      await cancelDailyDebtReminder();
    }
  }

  Future<TimeOfDay> getReminderTime() async {
    final prefs = await SharedPreferences.getInstance();
    final hour = prefs.getInt(_prefReminderHour) ?? 20;
    final minute = prefs.getInt(_prefReminderMinute) ?? 0;
    return TimeOfDay(hour: hour, minute: minute);
  }

  Future<void> setReminderTime(TimeOfDay time) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefReminderHour, time.hour);
    await prefs.setInt(_prefReminderMinute, time.minute);
  }
}
