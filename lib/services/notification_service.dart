import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/models.dart';
import 'storage_service.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  // Notification channel IDs
  static const String _rentChannelId = 'rent_reminders';
  static const String _rentChannelName = 'Rent Reminders';
  static const String _overdueChannelId = 'overdue_rent';
  static const String _overdueChannelName = 'Overdue Rent Alerts';

  // ─────────────────────────────────────────────────────────────
  // INITIALIZE
  // ─────────────────────────────────────────────────────────────
  static Future<void> initialize() async {
    if (_initialized) return;

    tz.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    // Create notification channels
    await _createChannels();
    _initialized = true;
  }

  static Future<void> _createChannels() async {
    final androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        _rentChannelId,
        _rentChannelName,
        description: 'Upcoming rent payment reminders',
        importance: Importance.high,
      ),
    );

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        _overdueChannelId,
        _overdueChannelName,
        description: 'Overdue rent payment alerts',
        importance: Importance.max,
        sound: RawResourceAndroidNotificationSound('overdue'),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // PERMISSIONS
  // ─────────────────────────────────────────────────────────────
  static Future<bool> requestPermission() async {
    final status = await Permission.notification.request();
    return status.isGranted;
  }

  static Future<bool> hasPermission() async {
    return await Permission.notification.isGranted;
  }

  // ─────────────────────────────────────────────────────────────
  // SCHEDULE RENT REMINDER
  // ─────────────────────────────────────────────────────────────
  static Future<void> scheduleRentReminder({
    required RentPayment payment,
    required Property property,
    int daysBefore = 3,
  }) async {
    if (!_initialized) await initialize();

    final reminderDate =
        payment.dueDate.subtract(Duration(days: daysBefore));
    if (reminderDate.isBefore(DateTime.now())) return;

    final id = _paymentNotificationId(payment.id);

    final tzDate = tz.TZDateTime.from(
      DateTime(reminderDate.year, reminderDate.month, reminderDate.day, 9, 0),
      tz.local,
    );

    await _plugin.zonedSchedule(
      id,
      'Rent Due in $daysBefore Days 🏠',
      '\${property.nickname}: \$${payment.amount.toStringAsFixed(0)} due on '
          '\${_formatDate(payment.dueDate)}',
      tzDate,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _rentChannelId,
          _rentChannelName,
          channelDescription: 'Upcoming rent payment reminders',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          styleInformation: BigTextStyleInformation(
            'Property: \${property.nickname}\n'
            'Address: \${property.address}\n'
            'Amount: \$\${payment.amount.toStringAsFixed(2)}\n'
            'Due Date: \${_formatDate(payment.dueDate)}',
          ),
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: 'payment:\${payment.id}',
    );
  }

  // ─────────────────────────────────────────────────────────────
  // OVERDUE ALERTS
  // ─────────────────────────────────────────────────────────────
  static Future<void> showOverdueAlert({
    required RentPayment payment,
    required Property property,
  }) async {
    if (!_initialized) await initialize();

    final daysOverdue =
        DateTime.now().difference(payment.dueDate).inDays;
    final id = _overdueNotificationId(payment.id);

    await _plugin.show(
      id,
      'Overdue Rent Alert ⚠️',
      '\${property.nickname}: \$${payment.amount.toStringAsFixed(0)} is '
          '\$daysOverdue day\${daysOverdue == 1 ? "" : "s"} overdue!',
      NotificationDetails(
        android: AndroidNotificationDetails(
          _overdueChannelId,
          _overdueChannelName,
          channelDescription: 'Overdue rent payment alerts',
          importance: Importance.max,
          priority: Priority.max,
          icon: '@mipmap/ic_launcher',
          color: const Color(0xFFEF4444),
          styleInformation: BigTextStyleInformation(
            'Property: \${property.nickname}\n'
            'Address: \${property.address}\n'
            'Amount Due: \$\${payment.amount.toStringAsFixed(2)}\n'
            'Was Due: \${_formatDate(payment.dueDate)}\n'
            'Days Overdue: \$daysOverdue',
          ),
          actions: [
            const AndroidNotificationAction('mark_paid', 'Mark as Paid',
                showsUserInterface: true),
            const AndroidNotificationAction('view', 'View Details',
                showsUserInterface: true),
          ],
        ),
      ),
      payload: 'overdue:\${payment.id}',
    );
  }

  // ─────────────────────────────────────────────────────────────
  // SCHEDULE ALL PENDING REMINDERS
  // ─────────────────────────────────────────────────────────────
  static Future<int> scheduleAllReminders() async {
    if (!_initialized) await initialize();
    if (!await hasPermission()) return 0;

    final properties = StorageService.getProperties();
    int scheduled = 0;

    for (final property in properties) {
      final payments = StorageService.getPayments(propertyId: property.id)
          .where((p) =>
              p.status != PaymentStatus.paid &&
              p.dueDate.isAfter(DateTime.now()))
          .toList();

      for (final payment in payments) {
        await scheduleRentReminder(
          payment: payment,
          property: property,
        );
        scheduled++;
      }
    }
    return scheduled;
  }

  // ─────────────────────────────────────────────────────────────
  // CHECK AND ALERT OVERDUE PAYMENTS
  // ─────────────────────────────────────────────────────────────
  static Future<int> checkAndAlertOverdue() async {
    if (!_initialized) await initialize();
    if (!await hasPermission()) return 0;

    final properties = StorageService.getProperties();
    int alerted = 0;

    for (final property in properties) {
      final overduePayments =
          StorageService.getPayments(propertyId: property.id)
              .where((p) =>
                  p.status != PaymentStatus.paid &&
                  p.dueDate.isBefore(DateTime.now()))
              .toList();

      for (final payment in overduePayments) {
        await showOverdueAlert(payment: payment, property: property);
        alerted++;
      }
    }
    return alerted;
  }

  // ─────────────────────────────────────────────────────────────
  // CANCEL
  // ─────────────────────────────────────────────────────────────
  static Future<void> cancelPaymentNotification(String paymentId) async {
    await _plugin.cancel(_paymentNotificationId(paymentId));
    await _plugin.cancel(_overdueNotificationId(paymentId));
  }

  static Future<void> cancelAllNotifications() async {
    await _plugin.cancelAll();
  }

  // ─────────────────────────────────────────────────────────────
  // HELPERS
  // ─────────────────────────────────────────────────────────────
  static void _onNotificationTap(NotificationResponse response) {
    // Navigation handled by the app's routing
    debugPrint('Notification tapped: \${response.payload}');
  }

  static int _paymentNotificationId(String paymentId) =>
      paymentId.hashCode & 0x7FFFFFFF;

  static int _overdueNotificationId(String paymentId) =>
      ('overdue_\$paymentId').hashCode & 0x7FFFFFFF;

  static String _formatDate(DateTime date) =>
      '\${_month(date.month)} \${date.day}, \${date.year}';

  static String _month(int m) => const [
        '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ][m];
}
