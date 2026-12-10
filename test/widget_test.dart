import 'package:flutter_test/flutter_test.dart';
import 'package:move_in_move_out_inspection/models/models.dart';

void main() {
  RentPayment make({double amount = 1000, double late = 0, double? paid, PaymentStatus s = PaymentStatus.missed}) =>
      RentPayment(
        id: 'p1',
        propertyId: 'a',
        amount: amount,
        dueDate: DateTime(2026, 12, 1),
        status: s,
        lateFee: late,
        amountPaid: paid,
      );

  test('unpaid rent owes the full amount', () {
    final p = make();
    expect(p.received, 0);
    expect(p.balance, 1000);
    expect(p.isPartial, false);
  });

  test('paid in full has no balance', () {
    final p = make(s: PaymentStatus.paid);
    expect(p.received, 1000);
    expect(p.balance, 0);
  });

  test('partial payment keeps a balance', () {
    final p = make(paid: 400, s: PaymentStatus.late);
    expect(p.received, 400);
    expect(p.balance, 600);
    expect(p.isPartial, true);
  });

  test('late fee is added to the total due', () {
    final p = make(late: 50);
    expect(p.totalDue, 1050);
    expect(p.balance, 1050);
  });

  test('json round trip keeps payment fields', () {
    final p = make(late: 25, paid: 100, s: PaymentStatus.late);
    final back = RentPayment.fromJson(p.toJson());
    expect(back.amount, 1000);
    expect(back.lateFee, 25);
    expect(back.amountPaid, 100);
    expect(back.status, PaymentStatus.late);
  });
}
