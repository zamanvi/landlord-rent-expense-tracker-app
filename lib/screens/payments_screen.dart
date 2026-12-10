import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/models.dart';
import '../services/storage_service.dart';
import 'property_detail_screen.dart';
import '../utils/format.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tab;
  List<RentPayment> _payments = [];
  List<Expense> _expenses = [];
  List<Property> _properties = [];

  // Search and filters (free)
  final _searchCtrl = TextEditingController();
  String _query = '';
  int? _year;            // null = all years
  String? _propertyId;   // null = all properties
  String _statusFilter = 'all'; // all | paid | unpaid
  bool _showFilters = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tab = TabController(length: 2, vsync: this);
    StorageService.dataChanged.addListener(_refresh);
    _refresh();
  }

  @override
  void dispose() {
    StorageService.dataChanged.removeListener(_refresh);
    WidgetsBinding.instance.removeObserver(this);
    _tab.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refresh();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _properties = StorageService.getProperties();
      final q = _query.trim().toLowerCase();
      bool matchesProp(String id) =>
          (_propertyId == null || _propertyId == id) &&
          (q.isEmpty || _propName(id).toLowerCase().contains(q));
      _payments = StorageService.getPayments().where((p) {
        if (_year != null && p.dueDate.year != _year) return false;
        if (_statusFilter == 'paid' && p.balance > 0.009) return false;
        if (_statusFilter == 'unpaid' && p.balance <= 0.009) return false;
        return matchesProp(p.propertyId) ||
            (q.isNotEmpty &&
                _propertyId == null &&
                p.notes.toLowerCase().contains(q));
      }).toList();
      _expenses = StorageService.getExpenses().where((e) {
        if (_year != null && e.date.year != _year) return false;
        return matchesProp(e.propertyId) ||
            (q.isNotEmpty &&
                _propertyId == null &&
                e.notes.toLowerCase().contains(q));
      }).toList();
    });
  }

  List<int> _yearOptions() {
    final years = <int>{DateTime.now().year};
    for (final p in StorageService.getPayments()) {
      years.add(p.dueDate.year);
    }
    for (final e in StorageService.getExpenses()) {
      years.add(e.date.year);
    }
    return years.toList()..sort((a, b) => b.compareTo(a));
  }

  Widget _filterBar() => Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) {
                      _query = v;
                      _refresh();
                    },
                    decoration: const InputDecoration(
                      hintText: 'Search property or notes',
                      prefixIcon: Icon(Icons.search, size: 20),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Filters',
                  onPressed: () =>
                      setState(() => _showFilters = !_showFilters),
                  icon: Icon(
                    (_year != null ||
                            _propertyId != null ||
                            _statusFilter != 'all')
                        ? Icons.filter_alt
                        : Icons.filter_alt_outlined,
                    color: (_year != null ||
                            _propertyId != null ||
                            _statusFilter != 'all')
                        ? kPrimary
                        : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
            if (_showFilters ||
                _year != null ||
                _propertyId != null ||
                _statusFilter != 'all') ...[
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  DropdownButton<int?>(
                    value: _year,
                    hint: const Text('Year'),
                    underline: const SizedBox(),
                    items: [
                      const DropdownMenuItem<int?>(
                          value: null, child: Text('All years')),
                      ..._yearOptions().map((y) => DropdownMenuItem<int?>(
                          value: y, child: Text('$y'))),
                    ],
                    onChanged: (v) {
                      _year = v;
                      _refresh();
                    },
                  ),
                  const SizedBox(width: 12),
                  DropdownButton<String?>(
                    value: _propertyId,
                    underline: const SizedBox(),
                    items: [
                      const DropdownMenuItem<String?>(
                          value: null, child: Text('All properties')),
                      ..._properties.map((p) => DropdownMenuItem<String?>(
                          value: p.id, child: Text(p.nickname))),
                    ],
                    onChanged: (v) {
                      _propertyId = v;
                      _refresh();
                    },
                  ),
                  const SizedBox(width: 12),
                  DropdownButton<String>(
                    value: _statusFilter,
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('All status')),
                      DropdownMenuItem(value: 'paid', child: Text('Paid')),
                      DropdownMenuItem(value: 'unpaid', child: Text('Unpaid')),
                    ],
                    onChanged: (v) {
                      _statusFilter = v ?? 'all';
                      _refresh();
                    },
                  ),
                ],
              ),
            ),
          ],
          ],
        ),
      );

  /// Quick add from this tab: choose the property, then the same sheets
  /// that the property screen uses.
  Future<void> _quickAdd(bool rent) async {
    if (_properties.isEmpty) return;
    String? id;
    if (_properties.length == 1) {
      id = _properties.first.id;
    } else {
      id = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Choose property',
                    style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        fontSize: 16)),
              ),
              for (final p in _properties)
                ListTile(
                  leading: const Icon(Icons.apartment_rounded),
                  title: Text(p.nickname),
                  onTap: () => Navigator.pop(ctx, p.id),
                ),
            ],
          ),
        ),
      );
    }
    if (id == null || !mounted) return;
    final propertyId = id;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => rent
          ? AddRentPaymentSheet(propertyId: propertyId)
          : AddExpenseSheet(propertyId: propertyId),
    );
    if (saved == true && mounted) _refresh();
  }

  String _propName(String propertyId) => _properties
      .where((p) => p.id == propertyId)
      .firstOrNull
      ?.nickname ?? 'Property';

  @override
  Widget build(BuildContext context) {
    final totalRent = _payments
        .where((p) => p.received > 0)
        .fold(0.0, (s, p) => s + p.received);
    final totalExp  = _expenses.fold(0.0, (s, e) => s + e.amount);
    final net = totalRent - totalExp;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payments & Expenses'),
        bottom: TabBar(
          controller: _tab,
          labelColor: kPrimary,
          indicatorColor: kPrimary,
          unselectedLabelColor: Colors.grey.shade500,
          labelStyle: const TextStyle(
              fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 13),
          tabs: const [Tab(text: 'Rent'), Tab(text: 'Expenses')],
        ),
      ),
      floatingActionButton: _properties.isEmpty
          ? null
          : ListenableBuilder(
              listenable: _tab,
              builder: (_, __) {
                final rent = _tab.index == 0;
                return FloatingActionButton.extended(
                  backgroundColor: kPrimary,
                  foregroundColor: Colors.white,
                  onPressed: () => _quickAdd(rent),
                  icon: const Icon(Icons.add),
                  label: Text(rent ? 'Add Payment' : 'Add Expense',
                      style: const TextStyle(
                          fontFamily: 'Inter', fontWeight: FontWeight.w600)),
                );
              }),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                _summaryChip('Collected', money(totalRent),
                    kPrimary),
                const SizedBox(width: 10),
                _summaryChip('Expenses', money(totalExp),
                    const Color(0xFFDC2626)),
                const SizedBox(width: 10),
                _summaryChip(
                    'Net',
                    money(net),
                    net >= 0
                        ? kPrimary
                        : const Color(0xFFDC2626)),
              ],
            ),
          ),
          _filterBar(),
          Expanded(
            child: TabBarView(
              controller: _tab,
              children: [
                _rentList(),
                _expenseList(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryChip(String label, String value, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          decoration: BoxDecoration(
            color: color.withAlpha(18),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: color)),
              Text(value,
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: color)),
            ],
          ),
        ),
      );

  Widget _rentList() {
    if (_payments.isEmpty) {
      return const Center(
        child: Text('No rent records yet.\nAdd a property, or tap Add Payment.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: Color(0xFF9CA3AF),
                height: 1.6)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      itemCount: _payments.length,
      itemBuilder: (_, i) {
        final p = _payments[i];
        final color = p.status == PaymentStatus.paid
            ? kPrimary
            : p.status == PaymentStatus.late
                ? kAmber
                : const Color(0xFFDC2626);
        final statusLabel = rentStatusLabel(p);
        final unpaid = p.status != PaymentStatus.paid;
        return GestureDetector(
         onTap: unpaid
             ? () async {
                 if (await showMarkPaid(context, p) && mounted) _refresh();
               }
             : null,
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
                    Text(_propName(p.propertyId),
                        style: const TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: Color(0xFF111827))),
                    Text(
                      DateFormat('MMM y').format(p.dueDate),
                      style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: Color(0xFF6B7280)),
                    ),
                    if (unpaid) ...[
                      const SizedBox(height: 4),
                      const Text('Tap to record payment',
                          style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: kPrimary)),
                    ],
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(money(p.totalDue),
                      style: const TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: Color(0xFF111827))),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                        color: color.withAlpha(25),
                        borderRadius: BorderRadius.circular(6)),
                    child: Text(statusLabel,
                        style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: color)),
                  ),
                ],
              ),
            ],
          ),
         ),
        );
      },
    );
  }

  Widget _expenseList() {
    if (_expenses.isEmpty) {
      return const Center(
        child: Text(
            'No expenses yet.\nTap Add Expense to log one.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: Color(0xFF9CA3AF),
                height: 1.6)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      itemCount: _expenses.length,
      itemBuilder: (_, i) {
        final e = _expenses[i];
        return Container(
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
                      '${_propName(e.propertyId)} · ${e.category.label}',
                      style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: Color(0xFF6B7280)),
                    ),
                  ],
                ),
              ),
              Text(money(e.amount, cents: true),
                  style: const TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: Color(0xFFDC2626))),
            ],
          ),
        );
      },
    );
  }
}
