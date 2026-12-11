import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';
import 'storage_service.dart';

class PdfService {
  static const _teal = PdfColor.fromInt(0xFF0F766E);
  static const _amber = PdfColor.fromInt(0xFFF59E0B);
  static const _grey = PdfColor.fromInt(0xFF6B7280);
  static const _lightGrey = PdfColor.fromInt(0xFFF3F4F6);
  static const _red = PdfColor.fromInt(0xFFEF4444);
  static const _black = PdfColor.fromInt(0xFF111827);

  // Inter is downloaded the first time and cached. Without internet the PDF
  // falls back to the built-in Helvetica so reports still work offline.
  static Future<pw.Font> _regularFont() async {
    try {
      return await PdfGoogleFonts.interRegular()
          .timeout(const Duration(seconds: 6));
    } catch (_) {
      return pw.Font.helvetica();
    }
  }

  static Future<pw.Font> _boldFont() async {
    try {
      return await PdfGoogleFonts.interBold()
          .timeout(const Duration(seconds: 6));
    } catch (_) {
      return pw.Font.helveticaBold();
    }
  }

  static final _usd = NumberFormat.currency(symbol: r'$', decimalDigits: 2);
  static final _dateFmt = DateFormat('MMM d, yyyy');

  // ─────────────────────────────────────────────────────────────
  // IRS SCHEDULE E — Annual Summary PDF
  // ─────────────────────────────────────────────────────────────
  static Future<File> generateScheduleE({
    required int year,
    String? propertyId,  // null = all properties
  }) async {
    final pdf = pw.Document();
    final font = await _regularFont();
    final fontBold = await _boldFont();

    final properties = propertyId != null
        ? StorageService.getProperties().where((p) => p.id == propertyId).toList()
        : StorageService.getProperties();

    final branding = StorageService.getBranding();

    for (final prop in properties) {
      final payments = StorageService.getPayments(propertyId: prop.id)
          .where((p) =>
              p.received > 0 &&
              p.paidDate != null &&
              p.paidDate!.year == year)
          .toList();

      final expenses = StorageService.getExpenses(propertyId: prop.id)
          .where((e) => e.date.year == year)
          .toList();

      final totalRent = payments.fold(0.0, (s, p) => s + p.received);
      final totalExp  = expenses.fold(0.0, (s, e) => s + e.amount);
      final netIncome = totalRent - totalExp;

      // Group expenses by IRS category
      final Map<ExpenseCategory, double> byCategory = {};
      for (final cat in ExpenseCategory.values) {
        byCategory[cat] = expenses
            .where((e) => e.category == cat)
            .fold(0.0, (s, e) => s + e.amount);
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.letter,
          margin: const pw.EdgeInsets.symmetric(horizontal: 36, vertical: 36),
          header: (context) => _buildHeader(
            font, fontBold, branding.companyName, year, prop),
          footer: (context) => _buildFooter(font, context),
          build: (context) => [
            pw.SizedBox(height: 12),
            // Income section
            _sectionTitle(fontBold, 'Part I — Rental Income'),
            pw.SizedBox(height: 6),
            _incomeTable(font, fontBold, payments, totalRent),
            pw.SizedBox(height: 16),
            // Expense section
            _sectionTitle(fontBold, 'Part II — Expenses (IRS Schedule E)'),
            pw.SizedBox(height: 6),
            _expenseTable(font, fontBold, byCategory, totalExp),
            pw.SizedBox(height: 16),
            // Net Income summary
            _summaryBox(font, fontBold, totalRent, totalExp, netIncome),
            pw.SizedBox(height: 20),
            // Expense detail
            if (expenses.isNotEmpty) ...[
              _sectionTitle(fontBold, 'Expense Detail Log'),
              pw.SizedBox(height: 6),
              _expenseDetail(font, fontBold, expenses),
            ],
          ],
        ),
      );
    }

    final dir  = await getApplicationDocumentsDirectory();
    final file = File(
        "${dir.path}/schedule_e_${year}${propertyId != null ? '_${propertyId}' : ''}.pdf");
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  // ─────────────────────────────────────────────────────────────
  // RENT RECEIPT PDF
  // ─────────────────────────────────────────────────────────────
  static Future<File> generateRentReceipt({
    required RentPayment payment,
    required Property property,
  }) async {
    final pdf = pw.Document();
    final font = await _regularFont();
    final fontBold = await _boldFont();
    final branding = StorageService.getBranding();

    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.all(48),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Header
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(20),
            decoration: pw.BoxDecoration(
              color: _teal,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  branding.companyName.isNotEmpty
                      ? branding.companyName : 'Rent Receipt',
                  style: pw.TextStyle(
                      font: fontBold, fontSize: 20,
                      color: PdfColors.white),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'RENT PAYMENT RECEIPT',
                  style: pw.TextStyle(
                      font: font, fontSize: 11,
                      color: PdfColors.white),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 24),
          // Property info
          _receiptRow(font, fontBold, 'Property',
              '${property.nickname} — ${property.address}'),
          _receiptRow(font, fontBold, 'Location',
              '${property.city}, ${property.state} ${property.zip}'),
          pw.SizedBox(height: 12),
          pw.Divider(color: _lightGrey),
          pw.SizedBox(height: 12),
          // Payment info
          _receiptRow(font, fontBold, 'Amount Paid',
              _usd.format(payment.amount)),
          _receiptRow(font, fontBold, 'Due Date',
              _dateFmt.format(payment.dueDate)),
          if (payment.paidDate != null)
            _receiptRow(font, fontBold, 'Date Paid',
                _dateFmt.format(payment.paidDate!)),
          _receiptRow(font, fontBold, 'Status',
              payment.status.name.toUpperCase()),
          if (payment.notes != null && payment.notes!.isNotEmpty)
            _receiptRow(font, fontBold, 'Notes', payment.notes!),
          pw.SizedBox(height: 24),
          pw.Divider(color: _lightGrey),
          pw.SizedBox(height: 12),
          pw.Text(
            'This receipt was generated by Landlord Rent Expense Tracker.',
            style: pw.TextStyle(font: font, fontSize: 9, color: _grey),
          ),
        ],
      ),
    ));

    final dir  = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/receipt_${payment.id}.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  // ─────────────────────────────────────────────────────────────
  // Share / Print helpers
  // ─────────────────────────────────────────────────────────────
  static Future<void> sharePdf(File file, {String? subject}) async {
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: subject ?? 'PDF Report',
    );
  }

  static Future<void> printPdf(File file) async {
    await Printing.layoutPdf(
      onLayout: (_) async => file.readAsBytes(),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // PDF widget helpers
  // ─────────────────────────────────────────────────────────────
  static pw.Widget _buildHeader(pw.Font font, pw.Font bold,
      String company, int year, Property prop) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _teal, width: 2)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(
              company.isNotEmpty ? company : 'Landlord Rent Expense Tracker Report',
              style: pw.TextStyle(font: bold, fontSize: 14, color: _teal),
            ),
            pw.Text(
              'IRS Schedule E Summary — Tax Year \$year',
              style: pw.TextStyle(font: font, fontSize: 10, color: _grey),
            ),
          ]),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text(
              prop.nickname,
              style: pw.TextStyle(font: bold, fontSize: 11, color: _black),
            ),
            pw.Text(
              prop.address,
              style: pw.TextStyle(font: font, fontSize: 9, color: _grey),
            ),
          ]),
        ],
      ),
    );
  }

  static pw.Widget _buildFooter(pw.Font font, pw.Context context) {
    return pw.Container(
      alignment: pw.Alignment.centerRight,
      margin: const pw.EdgeInsets.only(top: 8),
      child: pw.Text(
        'Page ${context.pageNumber} of ${context.pagesCount}  •  '
        'Generated by Landlord Rent Expense Tracker',
        style: pw.TextStyle(font: font, fontSize: 8, color: _grey),
      ),
    );
  }

  static pw.Widget _sectionTitle(pw.Font bold, String title) =>
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: pw.BoxDecoration(
          color: _teal,
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Text(title,
            style: pw.TextStyle(font: bold, fontSize: 11,
                color: PdfColors.white)),
      );

  static pw.Widget _incomeTable(pw.Font font, pw.Font bold,
      List<RentPayment> payments, double total) {
    return pw.Table(
      border: pw.TableBorder.all(color: _lightGrey),
      columnWidths: {
        0: const pw.FlexColumnWidth(2),
        1: const pw.FlexColumnWidth(2),
        2: const pw.FlexColumnWidth(1.5),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _lightGrey),
          children: ['Due Date', 'Paid Date', 'Amount'].map((h) =>
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(h,
                  style: pw.TextStyle(font: bold, fontSize: 9)),
            )).toList(),
        ),
        ...payments.map((p) => pw.TableRow(children: [
          _cell(font, _dateFmt.format(p.dueDate)),
          _cell(font, p.paidDate != null ? _dateFmt.format(p.paidDate!) : '—'),
          _cell(font, _usd.format(p.received), align: pw.TextAlign.right),
        ])),
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _lightGrey),
          children: [
            _cell(bold, 'Total Rent Collected', bold: true),
            _cell(bold, ''),
            _cell(bold, _usd.format(total),
                bold: true, align: pw.TextAlign.right),
          ],
        ),
      ],
    );
  }

  static pw.Widget _expenseTable(pw.Font font, pw.Font bold,
      Map<ExpenseCategory, double> byCategory, double total) {
    final rows = byCategory.entries
        .where((e) => e.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return pw.Table(
      border: pw.TableBorder.all(color: _lightGrey),
      columnWidths: {
        0: const pw.FlexColumnWidth(3),
        1: const pw.FlexColumnWidth(1.5),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _lightGrey),
          children: ['IRS Category', 'Amount'].map((h) =>
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(h,
                  style: pw.TextStyle(font: bold, fontSize: 9)),
            )).toList(),
        ),
        ...rows.map((e) => pw.TableRow(children: [
          _cell(font, e.key.label),
          _cell(font, _usd.format(e.value), align: pw.TextAlign.right),
        ])),
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _lightGrey),
          children: [
            _cell(bold, 'Total Expenses', bold: true),
            _cell(bold, _usd.format(total),
                bold: true, align: pw.TextAlign.right),
          ],
        ),
      ],
    );
  }

  static pw.Widget _summaryBox(pw.Font font, pw.Font bold,
      double income, double expenses, double net) {
    final isPositive = net >= 0;
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: isPositive
            ? const PdfColor.fromInt(0xFFDCFCE7)
            : const PdfColor.fromInt(0xFFFEE2E2),
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(
          color: isPositive
              ? const PdfColor.fromInt(0xFF22C55E)
              : _red,
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
        children: [
          _summaryItem(font, bold, 'Total Income', _usd.format(income), _teal),
          _summaryItem(font, bold, 'Total Expenses', _usd.format(expenses), _red),
          _summaryItem(font, bold, 'Net Income', _usd.format(net),
              isPositive
                  ? const PdfColor.fromInt(0xFF16A34A)
                  : _red),
        ],
      ),
    );
  }

  static pw.Widget _summaryItem(pw.Font font, pw.Font bold,
      String label, String value, PdfColor color) {
    return pw.Column(children: [
      pw.Text(label,
          style: pw.TextStyle(font: font, fontSize: 9, color: _grey)),
      pw.SizedBox(height: 4),
      pw.Text(value,
          style: pw.TextStyle(font: bold, fontSize: 14, color: color)),
    ]);
  }

  static pw.Widget _expenseDetail(pw.Font font, pw.Font bold,
      List<Expense> expenses) {
    return pw.Table(
      border: pw.TableBorder.all(color: _lightGrey),
      columnWidths: {
        0: const pw.FlexColumnWidth(2),
        1: const pw.FlexColumnWidth(2),
        2: const pw.FlexColumnWidth(1.5),
        3: const pw.FlexColumnWidth(1.5),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _lightGrey),
          children: ['Date', 'Description', 'Category', 'Amount'].map((h) =>
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(h,
                  style: pw.TextStyle(font: bold, fontSize: 9)),
            )).toList(),
        ),
        ...expenses.map((e) => pw.TableRow(children: [
          _cell(font, _dateFmt.format(e.date)),
          _cell(font, e.description),
          _cell(font, e.category.label),
          _cell(font, _usd.format(e.amount), align: pw.TextAlign.right),
        ])),
      ],
    );
  }

  static pw.Widget _cell(pw.Font font, String text,
      {bool bold = false, pw.TextAlign align = pw.TextAlign.left}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(text,
          textAlign: align,
          style: pw.TextStyle(font: font, fontSize: 9)),
    );
  }

  static pw.Widget _receiptRow(pw.Font font, pw.Font bold,
      String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 100,
            child: pw.Text(label,
                style: pw.TextStyle(font: bold, fontSize: 10, color: _grey)),
          ),
          pw.Expanded(
            child: pw.Text(value,
                style: pw.TextStyle(font: font, fontSize: 10, color: _black)),
          ),
        ],
      ),
    );
  }
  // ─────────────────────────────────────────────────────────────
  // INSPECTION REPORT PDF
  // ─────────────────────────────────────────────────────────────
  static Future<File> generateReport(
      Inspection inspection, BrandingSettings branding) async {
    final pdf = pw.Document();
    final font = await _regularFont();
    final fontBold = await _boldFont();

    final passCount = inspection.items.where((i) => i.status == ItemStatus.pass).length;
    final failCount = inspection.items.where((i) => i.status == ItemStatus.fail).length;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.symmetric(horizontal: 36, vertical: 36),
        build: (context) => [
          // Header
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(color: _teal),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('PROPERTY INSPECTION REPORT',
                    style: pw.TextStyle(
                        font: fontBold,
                        fontSize: 16,
                        color: PdfColors.white)),
                if (branding.companyName.isNotEmpty)
                  pw.Text(branding.companyName,
                      style: pw.TextStyle(
                          font: font, fontSize: 10, color: PdfColors.white)),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          // Property info
          _receiptRow(font, fontBold, 'Property', inspection.propertyAddress),
          _receiptRow(font, fontBold, 'Tenant/Client', inspection.clientName),
          _receiptRow(font, fontBold, 'Date', _dateFmt.format(inspection.date)),
          _receiptRow(font, fontBold, 'Template', inspection.templateName),
          pw.SizedBox(height: 8),
          // Summary
          pw.Row(children: [
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: const PdfColor(0.1, 0.8, 0.1),
                borderRadius: pw.BorderRadius.circular(6)),
              child: pw.Text('Pass: $passCount',
                  style: pw.TextStyle(font: fontBold, fontSize: 11, color: PdfColors.white)),
            ),
            pw.SizedBox(width: 8),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: _red,
                borderRadius: pw.BorderRadius.circular(6)),
              child: pw.Text('Fail: $failCount',
                  style: pw.TextStyle(font: fontBold, fontSize: 11, color: PdfColors.white)),
            ),
          ]),
          pw.SizedBox(height: 16),
          // Items
          pw.Text('Inspection Items',
              style: pw.TextStyle(font: fontBold, fontSize: 13, color: _black)),
          pw.SizedBox(height: 8),
          ...inspection.items.map((item) => pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 4),
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: pw.BoxDecoration(
              color: item.status == ItemStatus.fail
                  ? PdfColor.fromInt(0xFFFFEBEB)
                  : _lightGrey,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(children: [
              pw.Container(
                width: 60,
                child: pw.Text(
                  item.status.name.toUpperCase(),
                  style: pw.TextStyle(
                    font: fontBold,
                    fontSize: 9,
                    color: item.status == ItemStatus.pass
                        ? PdfColor.fromInt(0xFF16A34A)
                        : item.status == ItemStatus.fail
                            ? _red
                            : _grey,
                  ),
                ),
              ),
              pw.Expanded(
                child: pw.Text(item.label,
                    style: pw.TextStyle(font: font, fontSize: 10, color: _black)),
              ),
              if (item.note.isNotEmpty)
                pw.Text('Note: ${item.note}',
                    style: pw.TextStyle(font: font, fontSize: 9, color: _grey)),
            ]),
          )).toList(),
          if (inspection.generalNotes.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Text('General Notes',
                style: pw.TextStyle(font: fontBold, fontSize: 11, color: _black)),
            pw.SizedBox(height: 4),
            pw.Text(inspection.generalNotes,
                style: pw.TextStyle(font: font, fontSize: 10, color: _black)),
          ],
        ],
      ),
    );

    final dir = await getApplicationDocumentsDirectory();
    final file = File(
        "${dir.path}/inspection_${inspection.id}.pdf");
    await file.writeAsBytes(await pdf.save());
    return file;
  }

}
