import 'package:home_widget/home_widget.dart';
import 'storage_service.dart';
import '../models/models.dart';

/// Updates the Android home screen widget with current rent summary.
class WidgetService {
  static const _appGroupId = 'com.landlordapp.rentwidget';
  static const _widgetName = 'RentWidgetProvider';

  static Future<void> initialize() async {
    await HomeWidget.setAppGroupId(_appGroupId);
  }

  /// Call after any payment change to refresh widget data.
  static Future<void> updateWidget() async {
    try {
      final payments  = StorageService.getAllPayments();
      final now       = DateTime.now();
      final thisMonth = payments.where((p) {
        return p.dueDate.month == now.month && p.dueDate.year == now.year;
      }).toList();

      final totalDue  = thisMonth.fold(0.0, (s, p) => s + p.amount);
      final totalPaid = thisMonth
          .where((p) => p.isPaid)
          .fold(0.0, (s, p) => s + p.amount);
      final overdue   = payments
          .where((p) =>
              !p.isPaid &&
              p.dueDate.isBefore(now))
          .length;

      await HomeWidget.saveWidgetData<String>(
          'total_due', '\$${totalDue.toStringAsFixed(0)}');
      await HomeWidget.saveWidgetData<String>(
          'collected', '\$${totalPaid.toStringAsFixed(0)}');
      await HomeWidget.saveWidgetData<String>(
          'overdue_count', overdue.toString());
      await HomeWidget.saveWidgetData<String>(
          'month_label',
          _monthName(now.month));

      await HomeWidget.updateWidget(
        name: _widgetName,
        iOSName: _widgetName,
        androidName: _widgetName,
      );
    } catch (_) {
      // Widget update is best-effort — silent fail
    }
  }

  static String _monthName(int m) {
    const months = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return months[m];
  }
}
