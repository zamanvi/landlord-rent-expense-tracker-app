import 'package:home_widget/home_widget.dart';
import 'storage_service.dart';

/// Updates the Android home screen widget with current rent summary.
/// Widget layout lives in android/app/src/main/res/layout/rent_widget.xml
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
        final d = DateTime.tryParse(p.dueDate);
        return d != null && d.month == now.month && d.year == now.year;
      }).toList();

      final totalDue  = thisMonth.fold(0.0, (s, p) => s + p.amount);
      final totalPaid = thisMonth
          .where((p) => p.isPaid)
          .fold(0.0, (s, p) => s + p.amount);
      final overdue   = payments
          .where((p) =>
              !p.isPaid &&
              DateTime.tryParse(p.dueDate) != null &&
              DateTime.tryParse(p.dueDate)!.isBefore(now))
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
