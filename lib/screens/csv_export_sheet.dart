import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../services/csv_service.dart';
import '../services/storage_service.dart';

/// Bottom sheet: pick a year, then open the payments or expenses CSV.
Future<void> showCsvExportSheet(BuildContext context) async {
  final years = <int>{DateTime.now().year};
  for (final p in StorageService.getPayments()) {
    years.add(p.dueDate.year);
  }
  for (final e in StorageService.getExpenses()) {
    years.add(e.date.year);
  }
  final list = years.toList()..sort((a, b) => b.compareTo(a));
  int year = list.first;

  await showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Export CSV',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
              const SizedBox(height: 4),
              const Text('Share it with your accountant or open it in Excel or Google Sheets.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
              const SizedBox(height: 12),
              DropdownButton<int>(
                value: year,
                items: list
                    .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                    .toList(),
                onChanged: (v) => setS(() => year = v ?? year),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Rent payments'),
                onPressed: () async {
                  final f = await CsvService.exportPayments(year);
                  // Share sheet works on every phone (email, Drive, Sheets); opening a CSV
                  // directly fails silently when no spreadsheet app is installed.
                  await Share.shareXFiles([XFile(f.path, mimeType: 'text/csv')]);
                },
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Expenses'),
                onPressed: () async {
                  final f = await CsvService.exportExpenses(year);
                  // Share sheet works on every phone (email, Drive, Sheets); opening a CSV
                  // directly fails silently when no spreadsheet app is installed.
                  await Share.shareXFiles([XFile(f.path, mimeType: 'text/csv')]);
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
