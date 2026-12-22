import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/transaction_model.dart';

/// خدمة إشعار ملخص نهاية اليوم الساعة 8:00 مساءً (يعمل حتى عند إغلاق التطبيق)
class DailySummaryService {
  DailySummaryService._();
  static final DailySummaryService instance = DailySummaryService._();

  static const int _notificationId = 8000;
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Baghdad'));
    } catch (_) {}

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );
    _initialized = true;
  }

  String _buildSummaryBody(
    List<AccountingTx> txs,
    List<SalaryRecord> salaries,
  ) {
    final now = DateTime.now();
    bool isToday(DateTime d) =>
        d.year == now.year && d.month == now.month && d.day == now.day;

    double usdIn = 0, usdOut = 0, iqdIn = 0, iqdOut = 0;
    for (final tx in txs.where((t) => isToday(t.dateTime))) {
      if (tx.isUsd) {
        if (tx.isIn) {
          usdIn += tx.amount;
        } else {
          usdOut += tx.amount;
        }
      } else {
        if (tx.isIn) {
          iqdIn += tx.amount;
        } else {
          iqdOut += tx.amount;
        }
      }
    }
    for (final s in salaries.where((s) => s.isDelivered && isToday(s.dateTime))) {
      if (s.isUsd) {
        usdOut += s.amount;
      } else {
        iqdOut += s.amount;
      }
    }

    final usdFmt = NumberFormat('#,##0.00', 'en_US');
    final iqdFmt = NumberFormat('#,##0', 'en_US');
    return 'الدولار: داخل \$${usdFmt.format(usdIn)} | خارج \$${usdFmt.format(usdOut)}\n'
        'العراقي: داخل ${iqdFmt.format(iqdIn)} د.ع | خارج ${iqdFmt.format(iqdOut)} د.ع';
  }

  Future<void> scheduleDaily8Pm({
    required String letterhead,
    required List<AccountingTx> transactions,
    required List<SalaryRecord> salaries,
    bool enabled = true,
    int hour = 20,
    int minute = 0,
  }) async {
    await init();
    if (!enabled) {
      await _plugin.cancel(_notificationId);
      return;
    }

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    final body = _buildSummaryBody(transactions, salaries);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'daily_summary_channel',
        'ملخص نهاية اليوم',
        channelDescription: 'إشعار يومي الساعة 8:00 مساءً بملخص الداخل والخارج',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    await _plugin.zonedSchedule(
      _notificationId,
      'ملخص نهاية اليوم — $letterhead',
      body,
      scheduled,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> showNow({
    required String letterhead,
    required List<AccountingTx> transactions,
    required List<SalaryRecord> salaries,
  }) async {
    await init();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'daily_summary_channel',
        'ملخص نهاية اليوم',
        channelDescription: 'إشعار يومي الساعة 8:00 مساءً بملخص الداخل والخارج',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    await _plugin.show(
      _notificationId + 1,
      'ملخص نهاية اليوم — $letterhead',
      _buildSummaryBody(transactions, salaries),
      details,
    );
  }
}
