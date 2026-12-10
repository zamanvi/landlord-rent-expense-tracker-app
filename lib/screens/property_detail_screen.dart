import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../main.dart';
import '../models/models.dart';
import '../services/storage_service.dart';
import '../utils/format.dart';
import 'properties_screen.dart';
import 'new_inspection_screen.dart';
import 'inspection_run_screen.dart';
import 'paywall_screen.dart';
import 'tenant_tab.dart';

class PropertyDetailScreen extends StatefulWidget {
  final Property property;
  const PropertyDetailScreen({super.key, required this.property});

  @override
  State<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends State<PropertyDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;
  late Property _property;
  List<RentPayment> _payments = [];
  List<Expense>     _expenses = [];
  List<Inspection>  _inspections = [];

  @override
  void initState() {
    super.initState();
    _property = widget.property;
    _tab = TabController(length: 4, vsync: this);
    _refresh();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  void _refresh() {
    setState(() {
      _payments    = StorageService.getPayments(propertyId: _property.id);
      _expenses    = StorageService.getExpenses(propertyId: _property.id);
      _inspections = StorageService.getInspections()
          .where((i) => i.propertyId == _property.id)
          .toList();
    });
  }

  Future<void> _addRentPayment() async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => AddRentPaymentSheet(propertyId: _property.id),
    );
    if (result == true) _refresh();
  }

  /// Tap a rent entry to record the money received (full or partial).
  Future<void> _markPaid(RentPayment p) async {
    final saved = await showMarkPaid(context, p);
    if (saved && mounted) _refresh();
  }

  Future<void> _addExpense() async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => AddExpenseSheet(propertyId: _property.id),
    );
    if (result == true) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_property.nickname),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v != 'delete') return;
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Delete property?'),
                  content: Text(
                      'This deletes ${_property.nickname} with its rent, '
                      'expenses, tenant, lease, deposit and inspections. '
                      'This cannot be undone.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFDC2626)),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Delete')),
                  ],
                ),
              );
              if (ok != true) return;
              await StorageService.deleteProperty(_property.id);
              if (mounted) Navigator.of(context).pop();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'delete', child: Text('Delete property')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => AddPropertyScreen(existing: _property)));
              final updated = StorageService.getProperties()
                  .where((p) => p.id == _property.id)
                  .firstOrNull;
              if (updated != null) setState(() => _property = updated);
              // Saving a property can create this month's rent entry.
              if (mounted) _refresh();
            },
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          labelColor: kPrimary,
          indicatorColor: kPrimary,
          unselectedLabelColor: Colors.grey.shade500,
          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
          labelStyle: const TextStyle(
              fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 13),
          tabs: const [
            Tab(text: 'Rent'),
            Tab(text: 'Expenses'),
            Tab(text: 'Inspections'),
            Tab(text: 'Tenant'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          _RentTab(
              payments: _payments,
              onAdd: _addRentPayment,
              onTap: _markPaid,
              onDelete: (id) async {
                await StorageService.deletePayment(id);
                _refresh();
              }),
          _ExpensesTab(
              expenses: _expenses,
              onAdd: _addExpense,
              onDelete: (id) async {
                await StorageService.deleteExpense(id);
                _refresh();
              }),
          _InspectionsTab(
              inspections: _inspections,
              property: _property,
              onAdd: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => NewInspectionScreen(propertyId: _property.id)));
                _refresh();
              }),
          PropertyTenantTab(property: _property),
        ],
      ),
    );
  }
}

// ── Rent Tab ─────────────────────────────────
class _RentTab extends StatelessWidget {
  final List<RentPayment> payments;
  final VoidCallback onAdd;
  final void Function(RentPayment p) onTap;
  final void Function(String id) onDelete;
  const _RentTab(
      {required this.payments,
      required this.onAdd,
      required this.onTap,
      required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: payments.isEmpty
          ? _empty()
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: payments.length,
              itemBuilder: (_, i) => _card(payments[i]),
            ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kPrimary,
        foregroundColor: Colors.white,
        onPressed: onAdd,
        icon: const Icon(Icons.add),
        label: const Text('Add Payment',
            style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _card(RentPayment p) {
    final color = p.status == PaymentStatus.paid
        ? kPrimary
        : p.status == PaymentStatus.late
            ? kAmber
            : const Color(0xFFDC2626);
    final statusLabel = rentStatusLabel(p);
    return Dismissible(
      key: Key(p.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: const Color(0xFFDC2626),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) async => true,
      onDismissed: (_) => onDelete(p.id),
      child: GestureDetector(
       onTap: () => onTap(p),
       child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DateFormat('MMMM y').format(p.dueDate),
                    style: const TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: Color(0xFF111827)),
                  ),
                  Text(
                    'Due ${DateFormat('MMM d').format(p.dueDate)}'
                    '${p.received > 0 ? '  •  ${p.method}' : ''}'
                    '${p.isPartial ? '  •  balance ${money(p.balance)}' : ''}'
                    '${p.lateFee > 0 ? '  •  late fee ${money(p.lateFee)}' : ''}',
                    style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: Color(0xFF6B7280)),
                  ),
                  if (p.status != PaymentStatus.paid) ...[
                    const SizedBox(height: 6),
                    const Text(
                      'Tap to record payment',
                      style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: kPrimary),
                    ),
                  ],
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  money(p.totalDue),
                  style: const TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: Color(0xFF111827)),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: color.withAlpha(25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: color),
                  ),
                ),
              ],
            ),
          ],
        ),
       ),
      ),
    );
  }

  Widget _empty() => const Center(
        child: Text('No rent records yet.\nTap + to add a payment.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: 'Inter', fontSize: 13, color: Color(0xFF9CA3AF),
                height: 1.6)),
      );
}

// ── Expenses Tab ──────────────────────────────
class _ExpensesTab extends StatelessWidget {
  final List<Expense> expenses;
  final VoidCallback onAdd;
  final void Function(String id) onDelete;
  const _ExpensesTab(
      {required this.expenses, required this.onAdd, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final total = expenses.fold(0.0, (s, e) => s + e.amount);
    return Scaffold(
      body: Column(
        children: [
          if (expenses.isNotEmpty)
            Container(
              color: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  const Text('Total',
                      style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          color: Color(0xFF6B7280))),
                  const Spacer(),
                  Text(
                    money(total, cents: true),
                    style: const TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: Color(0xFFDC2626)),
                  ),
                ],
              ),
            ),
          Expanded(
            child: expenses.isEmpty
                ? const Center(
                    child: Text('No expenses yet.\nTap + to log an expense.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            color: Color(0xFF9CA3AF),
                            height: 1.6)),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: expenses.length,
                    itemBuilder: (ctx, i) => _card(ctx, expenses[i]),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kPrimary,
        foregroundColor: Colors.white,
        onPressed: onAdd,
        icon: const Icon(Icons.add),
        label: const Text('Add Expense',
            style:
                TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _card(BuildContext context, Expense e) {
    return Dismissible(
      key: Key(e.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: const Color(0xFFDC2626),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) async => true,
      onDismissed: (_) => onDelete(e.id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.description,
                      style: const TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: Color(0xFF111827))),
                  Text(
                    '${e.category.label} · ${DateFormat('MMM d, y').format(e.date)}',
                    style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: Color(0xFF6B7280)),
                  ),
                ],
              ),
            ),
            Text(
              money(e.amount, cents: true),
              style: const TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: Color(0xFFDC2626)),
            ),
            if (e.receiptPhotoPath != null) ...[
              const SizedBox(height: 4),
              GestureDetector(
                onTap: () => _showReceiptPhoto(context, e.receiptPhotoPath!),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F766E).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.receipt_long, size: 12, color: Color(0xFF0F766E)),
                      SizedBox(width: 3),
                      Text('Receipt',
                          style: TextStyle(
                              fontSize: 10,
                              color: Color(0xFF0F766E),
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showReceiptPhoto(BuildContext context, String photoPath) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              child: Image.file(File(photoPath), fit: BoxFit.contain),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Inspections Tab ───────────────────────────
class _InspectionsTab extends StatelessWidget {
  final List<Inspection> inspections;
  final Property property;
  final VoidCallback onAdd;
  const _InspectionsTab(
      {required this.inspections,
      required this.property,
      required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: inspections.isEmpty
          ? const Center(
              child: Text('No inspections for this property yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: Color(0xFF9CA3AF),
                      height: 1.6)),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: inspections.length,
              itemBuilder: (_, i) {
                final ins = inspections[i];
                final passed = ins.items
                    .where((it) => it.status == ItemStatus.pass)
                    .length;
                return GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => InspectionRunScreen(inspection: ins),
                    ),
                  ),
                  child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.checklist_rounded,
                          color: kPrimary, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(ins.templateName,
                                style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: Color(0xFF111827))),
                            Text(
                              DateFormat('MMM d, y').format(ins.date),
                              style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  color: Color(0xFF6B7280)),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '$passed/${ins.items.length} ✓',
                        style: const TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: kPrimary),
                      ),
                    ],
                  ),
                  ),
                );
              }),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kPrimary,
        foregroundColor: Colors.white,
        onPressed: onAdd,
        icon: const Icon(Icons.add),
        label: const Text('New Inspection',
            style:
                TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600)),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// BOTTOM SHEETS — Add Rent Payment / Add Expense
// ─────────────────────────────────────────────

class AddRentPaymentSheet extends StatefulWidget {
  final String propertyId;
  const AddRentPaymentSheet({super.key, required this.propertyId});

  @override
  State<AddRentPaymentSheet> createState() => _AddRentPaymentSheetState();
}

class _AddRentPaymentSheetState extends State<AddRentPaymentSheet> {
  final _amountCtrl = TextEditingController();
  final _notesCtrl  = TextEditingController();
  DateTime _dueDate  = DateTime.now();
  DateTime? _paidDate;
  PaymentStatus _status = PaymentStatus.paid;
  bool _saving = false;
  String? _receiptPhotoPath;
  String _method = 'Cash';
  final _receivedCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Start from the property's monthly rent; the landlord can still change it.
    final rent = StorageService.getProperties()
        .where((p) => p.id == widget.propertyId)
        .map((p) => p.monthlyRent)
        .firstOrNull;
    if (rent != null && rent > 0) {
      _amountCtrl.text =
          rent == rent.roundToDouble() ? rent.toStringAsFixed(0) : rent.toStringAsFixed(2);
    }
  }

  Future<void> _pickReceipt() async {
    if (!StorageService.isPro) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PaywallScreen()),
      );
      if (mounted) setState(() {});
      return;
    }
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final img = await picker.pickImage(source: source, imageQuality: 70);
    if (img != null) setState(() => _receiptPhotoPath = img.path);
  }

  Future<void> _pickDate(bool isPaid) async {
    final d = await showDatePicker(
      context: context,
      initialDate: isPaid ? (_paidDate ?? DateTime.now()) : _dueDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (d == null) return;
    setState(() {
      if (isPaid) {
        _paidDate = d;
      } else {
        _dueDate = d;
      }
    });
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter a valid amount')));
      return;
    }
    setState(() => _saving = true);
    // Partial payment: money received is less than the rent. The month stays
    // open (Late) and the balance is shown on the card.
    double? receivedAmount;
    var status = _status;
    if (_status == PaymentStatus.paid) {
      final r = double.tryParse(_receivedCtrl.text.trim());
      if (r != null && r > 0 && r < amount) {
        receivedAmount = r;
        status = PaymentStatus.late;
      }
    }
    final hasMoney = status == PaymentStatus.paid || receivedAmount != null;
    final p = RentPayment(
      id: const Uuid().v4(),
      propertyId: widget.propertyId,
      amount: amount,
      dueDate: _dueDate,
      paidDate: hasMoney ? (_paidDate ?? DateTime.now()) : null,
      status: status,
      notes: _notesCtrl.text.trim(),
      amountPaid: receivedAmount,
      method: _method,
      receiptPhotoPath: _receiptPhotoPath,
    );
    await StorageService.savePayment(p);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('MMM d, y');
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Add Rent Payment',
              style: TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  color: Color(0xFF111827))),
          const SizedBox(height: 16),
          TextFormField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'Amount (\$)', hintText: '1500'),
            style: const TextStyle(fontFamily: 'Inter', fontSize: 15),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickDate(false),
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text('Due: ${fmt.format(_dueDate)}',
                      style: const TextStyle(
                          fontFamily: 'Inter', fontSize: 13)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SegmentedButton<PaymentStatus>(
            segments: const [
              ButtonSegment(value: PaymentStatus.paid, label: Text('Paid')),
              ButtonSegment(value: PaymentStatus.late, label: Text('Late')),
              ButtonSegment(value: PaymentStatus.missed, label: Text('Unpaid')),
            ],
            selected: {_status},
            onSelectionChanged: (s) => setState(() => _status = s.first),
            style: ButtonStyle(
              textStyle: WidgetStateProperty.all(
                  const TextStyle(fontFamily: 'Inter', fontSize: 12)),
            ),
          ),
          if (_status == PaymentStatus.paid) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => _pickDate(true),
              icon: const Icon(Icons.check_circle_outline, size: 16),
              label: Text(
                  'Paid on: ${fmt.format(_paidDate ?? DateTime.now())}',
                  style: const TextStyle(fontFamily: 'Inter', fontSize: 13)),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _receivedCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'Amount received (leave empty if in full)',
                  hintText: 'Partial payment, e.g. 800'),
              style: const TextStyle(fontFamily: 'Inter', fontSize: 15),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _method,
              decoration: const InputDecoration(labelText: 'Payment method'),
              items: kPaymentMethods
                  .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                  .toList(),
              onChanged: (v) => setState(() => _method = v ?? 'Cash'),
            ),
          ],
          const SizedBox(height: 12),
          // Receipt photo
          if (_receiptPhotoPath != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                File(_receiptPhotoPath!),
                height: 120,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pickReceipt,
            icon: const Icon(Icons.receipt_long, size: 16),
            label: Text(_receiptPhotoPath == null
                ? 'Attach Receipt Photo'
                : 'Change Receipt Photo'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF0F766E),
              side: const BorderSide(color: Color(0xFF0F766E)),
            ),
          ),
          if (_receiptPhotoPath != null)
            TextButton(
              onPressed: () => setState(() => _receiptPhotoPath = null),
              child: Text('Remove Photo',
                  style: TextStyle(color: Colors.red.shade600, fontSize: 12)),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : const Text('Save Payment'),
          ),
        ],
      ),
    );
  }
}

class AddExpenseSheet extends StatefulWidget {
  final String propertyId;
  const AddExpenseSheet({super.key, required this.propertyId});

  @override
  State<AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends State<AddExpenseSheet> {
  final _descCtrl   = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _notesCtrl  = TextEditingController();
  ExpenseCategory _category = ExpenseCategory.repairs;
  DateTime _date = DateTime.now();
  bool _saving = false;
  String? _receiptPhotoPath;

  Future<void> _pickReceipt() async {
    if (!StorageService.isPro) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PaywallScreen()),
      );
      if (mounted) setState(() {});
      return;
    }
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final img = await picker.pickImage(source: source, imageQuality: 80);
    if (img != null) setState(() => _receiptPhotoPath = img.path);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    final desc   = _descCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (desc.isEmpty || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter description and amount')));
      return;
    }
    setState(() => _saving = true);
    final e = Expense(
      id: const Uuid().v4(),
      propertyId: widget.propertyId,
      description: desc,
      amount: amount,
      category: _category,
      date: _date,
      notes: _notesCtrl.text.trim(),
      receiptPhotoPath: _receiptPhotoPath,
    );
    await StorageService.saveExpense(e);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Add Expense',
              style: TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  color: Color(0xFF111827))),
          const SizedBox(height: 16),
          TextFormField(
            controller: _descCtrl,
            decoration: const InputDecoration(
                labelText: 'Description', hintText: 'Roof repair'),
            style: const TextStyle(fontFamily: 'Inter', fontSize: 15),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'Amount (\$)', hintText: '250.00'),
            style: const TextStyle(fontFamily: 'Inter', fontSize: 15),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ExpenseCategory>(
            value: _category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: ExpenseCategory.values
                .map((c) => DropdownMenuItem(
                      value: c,
                      child: Text(c.label,
                          style: const TextStyle(
                              fontFamily: 'Inter', fontSize: 14)),
                    ))
                .toList(),
            onChanged: (v) => setState(() => _category = v!),
            style: const TextStyle(fontFamily: 'Inter', fontSize: 14,
                color: Color(0xFF111827)),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today, size: 16),
            label: Text(
                'Date: ${DateFormat('MMM d, y').format(_date)}',
                style: const TextStyle(fontFamily: 'Inter', fontSize: 13)),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : const Text('Save Expense'),
          ),
        ],
      ),
    );
  }
}


class _PaidResult {
  final double amount;
  final String method;
  final DateTime date;
  const _PaidResult(this.amount, this.method, this.date);
}

/// Asks how much was received and saves it. Returns true when saved.
/// Used by the property Rent tab, the Home list and the Payments tab, so the
/// rule for paid or partial is in one place.
Future<bool> showMarkPaid(BuildContext context, RentPayment p) async {
  final result = await showDialog<_PaidResult>(
    context: context,
    builder: (ctx) => _MarkPaidDialog(payment: p),
  );
  if (result == null || result.amount <= 0) return false;
  final total = p.received + result.amount;
  p.method = result.method;
  p.paidDate = result.date;
  if (total + 0.009 >= p.totalDue) {
    p.status = PaymentStatus.paid;
    p.amountPaid = null;
  } else {
    p.status = PaymentStatus.late;
    p.amountPaid = total;
  }
  await StorageService.savePayment(p);
  return true;
}

/// Owns its own controller so it is disposed together with the dialog route.
class _MarkPaidDialog extends StatefulWidget {
  final RentPayment payment;
  const _MarkPaidDialog({required this.payment});

  @override
  State<_MarkPaidDialog> createState() => _MarkPaidDialogState();
}

class _MarkPaidDialogState extends State<_MarkPaidDialog> {
  late final TextEditingController _amount;
  late String _method;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    final p = widget.payment;
    _amount = TextEditingController(
        text: (p.balance > 0 ? p.balance : p.totalDue).toStringAsFixed(2));
    _method = kPaymentMethods.contains(p.method) ? p.method : 'Cash';
    _date = p.paidDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.payment;
    return AlertDialog(
      title: Text(DateFormat('MMMM y').format(p.dueDate)),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Due ${money(p.totalDue, cents: true)}'
              '${p.received > 0 ? '  \u2022  received ${money(p.received, cents: true)}' : ''}'),
          const SizedBox(height: 8),
          TextField(
            controller: _amount,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'Amount received now (\$)'),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _method,
            decoration: const InputDecoration(labelText: 'Method'),
            items: kPaymentMethods
                .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                .toList(),
            onChanged: (v) => setState(() => _method = v ?? 'Cash'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () async {
              final d = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2035));
              if (d != null) setState(() => _date = d);
            },
            child: Text('Paid on ${DateFormat('MMM d, y').format(_date)}'),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            _PaidResult(
                double.tryParse(_amount.text.trim()) ?? 0, _method, _date),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
