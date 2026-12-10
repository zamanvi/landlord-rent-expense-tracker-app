import 'package:intl/intl.dart';
import '../models/models.dart';

/// US dollars with thousands commas, for display only.
/// Whole amounts show no cents unless [cents] is true.
String money(num v, {bool cents = false}) {
  final whole = (v - v.roundToDouble()).abs() < 0.005;
  final f = NumberFormat.currency(
      locale: 'en_US',
      symbol: r'$',
      decimalDigits: (cents || !whole) ? 2 : 0);
  return f.format(v);
}

/// One status word for a rent entry, used on every screen.
String rentStatusLabel(RentPayment p) {
  if (p.status == PaymentStatus.paid) return 'Paid';
  if (p.isPartial) return 'Partial';
  if (p.status == PaymentStatus.late) return 'Late';
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return p.dueDate.isAfter(today) ? 'Due' : 'Overdue';
}
