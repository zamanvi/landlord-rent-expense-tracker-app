import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/models.dart';
import '../services/storage_service.dart';

/// Rent roll: for each month, rent due versus rent collected (free).
class RentRollScreen extends StatefulWidget {
  const RentRollScreen({super.key});

  @override
  State<RentRollScreen> createState() => _RentRollScreenState();
}

class _RentRollScreenState extends State<RentRollScreen> {
  int _year = DateTime.now().year;
  final _usd = NumberFormat.currency(symbol: '\$', decimalDigits: 0);

  @override
  Widget build(BuildContext context) {
    final props = {for (final p in StorageService.getProperties()) p.id: p};
    final all = StorageService.getPayments()
        .where((p) => p.dueDate.year == _year)
        .toList();
    final years = <int>{DateTime.now().year};
    for (final p in StorageService.getPayments()) {
      years.add(p.dueDate.year);
    }
    final yearList = years.toList()..sort((a, b) => b.compareTo(a));

    double due = 0, got = 0;
    final rows = <Widget>[];
    for (var m = 1; m <= 12; m++) {
      final list = all.where((p) => p.dueDate.month == m).toList();
      if (list.isEmpty) continue;
      final d = list.fold(0.0, (s, p) => s + p.totalDue);
      final c = list.fold(0.0, (s, p) => s + p.received);
      due += d;
      got += c;
      final open = list.where((p) => p.balance > 0.009).toList();
      rows.add(Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text(DateFormat('MMMM').format(DateTime(_year, m)),
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15)),
                ),
                Text('${_usd.format(c)} of ${_usd.format(d)}',
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: c >= d ? kPrimary : const Color(0xFFDC2626))),
              ]),
              for (final p in open)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${props[p.propertyId]?.nickname ?? 'Property'}: '
                    '${_usd.format(p.balance)} unpaid',
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF6B7280)),
                  ),
                ),
            ],
          ),
        ),
      ));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Rent Roll')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButton<int>(
            value: _year,
            items: yearList
                .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                .toList(),
            onChanged: (v) => setState(() => _year = v ?? _year),
          ),
          Card(
            color: kPrimary.withAlpha(20),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Year total: ${_usd.format(got)} collected of ${_usd.format(due)} due',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('No rent entries for this year.')),
            )
          else
            ...rows,
        ],
      ),
    );
  }
}
