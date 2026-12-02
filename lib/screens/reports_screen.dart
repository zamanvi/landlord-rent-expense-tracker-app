import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import '../models/models.dart';
import '../services/pdf_service.dart';
import '../services/storage_service.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const _teal = Color(0xFF0F766E);
  static const _amber = Color(0xFFF59E0B);

  int _selectedYear = DateTime.now().year;
  String? _selectedPropertyId; // null = all
  bool _isGenerating = false;
  File? _lastGeneratedFile;

  final _usd = NumberFormat.currency(symbol: r'$', decimalDigits: 2);

  List<Property> get _properties => StorageService.getProperties();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports & Export'),
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // IRS Schedule E section
            _sectionCard(
              icon: Icons.receipt_long,
              title: 'IRS Schedule E',
              subtitle: 'Annual rental income & expense summary for tax filing',
              color: _teal,
              children: [
                // Year picker
                _buildYearPicker(),
                const SizedBox(height: 12),
                // Property selector
                _buildPropertySelector(),
                const SizedBox(height: 16),
                // Preview stats
                _buildPreviewStats(),
                const SizedBox(height: 16),
                // Export button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _isGenerating ? null : _generateScheduleE,
                    icon: _isGenerating
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white),
                          )
                        : const Icon(Icons.picture_as_pdf),
                    label: Text(_isGenerating
                        ? 'Generating PDF...'
                        : 'Export Schedule E PDF'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _teal,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                if (_lastGeneratedFile != null) ...[
                  const SizedBox(height: 10),
                  _openLastFileButton(),
                ],
              ],
            ),
            const SizedBox(height: 16),
            // Rent Receipt section
            _sectionCard(
              icon: Icons.home,
              title: 'Rent Receipts',
              subtitle: 'Generate PDF receipts for individual payments',
              color: _amber,
              children: [
                _buildReceiptList(),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // YEAR PICKER
  // ─────────────────────────────────────────────────────────────
  Widget _buildYearPicker() {
    final years = List.generate(5, (i) => DateTime.now().year - i);
    return Row(
      children: [
        const Text('Tax Year:',
            style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: _selectedYear,
                items: years
                    .map((y) => DropdownMenuItem(
                          value: y,
                          child: Text(y.toString()),
                        ))
                    .toList(),
                onChanged: (y) => setState(() => _selectedYear = y!),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────
  // PROPERTY SELECTOR
  // ─────────────────────────────────────────────────────────────
  Widget _buildPropertySelector() {
    return Row(
      children: [
        const Text('Property:',
            style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                value: _selectedPropertyId,
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All Properties'),
                  ),
                  ..._properties.map((p) => DropdownMenuItem(
                        value: p.id,
                        child: Text(p.nickname,
                            overflow: TextOverflow.ellipsis),
                      )),
                ],
                onChanged: (v) =>
                    setState(() => _selectedPropertyId = v),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────
  // PREVIEW STATS
  // ─────────────────────────────────────────────────────────────
  Widget _buildPreviewStats() {
    final props = _selectedPropertyId != null
        ? _properties
            .where((p) => p.id == _selectedPropertyId)
            .toList()
        : _properties;

    double totalRent = 0;
    double totalExp = 0;

    for (final p in props) {
      final payments =
          StorageService.getPayments(propertyId: p.id)
              .where((pay) =>
                  pay.status == PaymentStatus.paid &&
                  pay.paidDate != null &&
                  pay.paidDate!.year == _selectedYear)
              .toList();
      final expenses =
          StorageService.getExpenses(propertyId: p.id)
              .where((e) => e.date.year == _selectedYear)
              .toList();

      totalRent += payments.fold(0.0, (s, p) => s + p.amount);
      totalExp += expenses.fold(0.0, (s, e) => s + e.amount);
    }

    final net = totalRent - totalExp;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _statItem('Income', _usd.format(totalRent), _teal),
          _divider(),
          _statItem('Expenses', _usd.format(totalExp), Colors.red.shade600),
          _divider(),
          _statItem('Net', _usd.format(net),
              net >= 0 ? Colors.green.shade700 : Colors.red.shade700),
        ],
      ),
    );
  }

  Widget _statItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 11, color: Colors.grey.shade600)),
        const SizedBox(height: 4),
        Text(value,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: color)),
      ],
    );
  }

  Widget _divider() => Container(
        height: 36,
        width: 1,
        color: Colors.grey.shade300,
      );

  // ─────────────────────────────────────────────────────────────
  // RECEIPT LIST
  // ─────────────────────────────────────────────────────────────
  Widget _buildReceiptList() {
    final recentPaid = <MapEntry<RentPayment, Property>>[];

    for (final prop in _properties) {
      final paid = StorageService.getPayments(propertyId: prop.id)
          .where((p) => p.status == PaymentStatus.paid)
          .toList()
        ..sort((a, b) =>
            (b.paidDate ?? b.dueDate)
                .compareTo(a.paidDate ?? a.dueDate));
      for (final p in paid.take(3)) {
        recentPaid.add(MapEntry(p, prop));
      }
    }

    recentPaid.sort((a, b) =>
        (b.key.paidDate ?? b.key.dueDate)
            .compareTo(a.key.paidDate ?? a.key.dueDate));

    if (recentPaid.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text('No paid payments yet.',
            style: TextStyle(color: Colors.grey)),
      );
    }

    return Column(
      children: recentPaid.take(10).map((entry) {
        final payment = entry.key;
        final prop = entry.value;
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: _amber.withOpacity(0.15),
            child: const Icon(Icons.receipt, color: _amber, size: 20),
          ),
          title: Text(prop.nickname,
              style: const TextStyle(fontWeight: FontWeight.w600,
                  fontSize: 13)),
          subtitle: Text(
            _usd.format(payment.amount) +
                (payment.paidDate != null
                    ? '  •  Paid \${_fmt(payment.paidDate!)}'
                    : ''),
            style: const TextStyle(fontSize: 12),
          ),
          trailing: IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined, color: _amber),
            tooltip: 'Download Receipt',
            onPressed: () => _generateReceipt(payment, prop),
          ),
        );
      }).toList(),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // OPEN LAST FILE BUTTON
  // ─────────────────────────────────────────────────────────────
  Widget _openLastFileButton() {
    return OutlinedButton.icon(
      onPressed: () => OpenFilex.open(_lastGeneratedFile!.path),
      icon: const Icon(Icons.open_in_new, size: 16),
      label: const Text('Open Last Generated PDF'),
      style: OutlinedButton.styleFrom(
        foregroundColor: _teal,
        side: const BorderSide(color: _teal),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // ACTIONS
  // ─────────────────────────────────────────────────────────────
  Future<void> _generateScheduleE() async {
    if (_properties.isEmpty) {
      _snack('No properties found. Add a property first.');
      return;
    }
    setState(() => _isGenerating = true);
    try {
      final file = await PdfService.generateScheduleE(
        year: _selectedYear,
        propertyId: _selectedPropertyId,
      );
      setState(() {
        _lastGeneratedFile = file;
        _isGenerating = false;
      });
      _showExportOptions(file,
          subject: 'IRS Schedule E - \$_selectedYear');
    } catch (e) {
      setState(() => _isGenerating = false);
      _snack('Error generating PDF: \$e');
    }
  }

  Future<void> _generateReceipt(
      RentPayment payment, Property property) async {
    try {
      final file = await PdfService.generateRentReceipt(
          payment: payment, property: property);
      _showExportOptions(file, subject: 'Rent Receipt');
    } catch (e) {
      _snack('Error generating receipt: \$e');
    }
  }

  void _showExportOptions(File file, {String? subject}) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            const Text('PDF Ready',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('What would you like to do?',
                style: TextStyle(color: Colors.grey.shade600)),
            const SizedBox(height: 16),
            ListTile(
              leading:
                  const Icon(Icons.share, color: Color(0xFF0F766E)),
              title: const Text('Share PDF'),
              onTap: () {
                Navigator.pop(context);
                PdfService.sharePdf(file, subject: subject);
              },
            ),
            ListTile(
              leading: const Icon(Icons.print, color: Color(0xFF0F766E)),
              title: const Text('Print PDF'),
              onTap: () {
                Navigator.pop(context);
                PdfService.printPdf(file);
              },
            ),
            ListTile(
              leading: const Icon(Icons.open_in_new,
                  color: Color(0xFF0F766E)),
              title: const Text('Open PDF'),
              onTap: () {
                Navigator.pop(context);
                OpenFilex.open(file.path);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // UI HELPERS
  // ─────────────────────────────────────────────────────────────
  Widget _sectionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 2,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: color)),
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600)),
                  ],
                ),
              ),
            ]),
            const Divider(height: 24),
            ...children,
          ],
        ),
      ),
    );
  }

  String _fmt(DateTime d) =>
      '\${_month(d.month)} \${d.day}, \${d.year}';

  static String _month(int m) => const [
        '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ][m];

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }
}
