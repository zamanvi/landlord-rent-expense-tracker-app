import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import '../models/models.dart';
import 'storage_service.dart';

/// CSV export for the accountant (opens in Excel and Google Sheets).
class CsvService {
  static final _d = DateFormat('yyyy-MM-dd');

  static String _cell(Object? v) {
    final s = v?.toString() ?? '';
    if (s.contains(',') || s.contains('"') || s.contains('\n')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  static String _row(List<Object?> cells) => cells.map(_cell).join(',');

  static Future<File> _write(String name, List<String> lines) async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/$name');
    // BOM so Excel reads UTF-8 correctly.
    await f.writeAsString('﻿${lines.join('\r\n')}\r\n');
    return f;
  }

  static Future<File> exportPayments(int year) async {
    final props = {for (final p in StorageService.getProperties()) p.id: p};
    final lines = <String>[
      _row(['Property', 'Due date', 'Paid date', 'Rent due', 'Late fee',
        'Received', 'Balance', 'Method', 'Status', 'Notes']),
    ];
    final list = StorageService.getPayments()
        .where((p) => p.dueDate.year == year)
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    for (final p in list) {
      lines.add(_row([
        props[p.propertyId]?.nickname ?? '',
        _d.format(p.dueDate),
        p.paidDate == null ? '' : _d.format(p.paidDate!),
        p.amount.toStringAsFixed(2),
        p.lateFee.toStringAsFixed(2),
        p.received.toStringAsFixed(2),
        p.balance.toStringAsFixed(2),
        p.method,
        p.status.name,
        p.notes,
      ]));
    }
    return _write('rent_payments_$year.csv', lines);
  }

  static Future<File> exportExpenses(int year) async {
    final props = {for (final p in StorageService.getProperties()) p.id: p};
    final lines = <String>[
      _row(['Property', 'Date', 'Category', 'Amount', 'Notes']),
    ];
    final list = StorageService.getExpenses()
        .where((e) => e.date.year == year)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    for (final e in list) {
      lines.add(_row([
        props[e.propertyId]?.nickname ?? '',
        _d.format(e.date),
        e.category.label,
        e.amount.toStringAsFixed(2),
        e.notes,
      ]));
    }
    return _write('expenses_$year.csv', lines);
  }
}
