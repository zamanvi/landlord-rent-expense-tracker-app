import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/models.dart';
import '../services/storage_service.dart';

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tab = TabController(length: 2, vsync: this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tab.dispose();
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
      _payments   = StorageService.getPayments();
      _expenses   = StorageService.getExpenses();
      _properties = StorageService.getProperties();
    });
  }

  String _propName(String propertyId) => _properties
      .where((p) => p.id == propertyId)
      .firstOrNull
      ?.nickname ?? 'Property';

  @override
  Widget build(BuildContext context) {
    final totalRent = _payments
        .where((p) => p.status == PaymentStatus.paid)
        .fold(0.0, (s, p) => s + p.amount);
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
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                _summaryChip('Collected', '\$${totalRent.toStringAsFixed(0)}',
                    kPrimary),
                const SizedBox(width: 10),
                _summaryChip('Expenses', '\$${totalExp.toStringAsFixed(0)}',
                    const Color(0xFFDC2626)),
                const SizedBox(width: 10),
                _summaryChip(
                    'Net',
                    '\$${net.toStringAsFixed(0)}',
                    net >= 0
                        ? kPrimary
                        : const Color(0xFFDC2626)),
              ],
            ),
          ),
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
        child: Text('No rent records yet.\nAdd properties and log payments.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: Color(0xFF9CA3AF),
                height: 1.6)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _payments.length,
      itemBuilder: (_, i) {
        final p = _payments[i];
        final color = p.status == PaymentStatus.paid
            ? kPrimary
            : p.status == PaymentStatus.late
                ? kAmber
                : const Color(0xFFDC2626);
        final statusLabel = p.status.name[0].toUpperCase() +
            p.status.name.substring(1);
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
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('\$${p.amount.toStringAsFixed(0)}',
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
        );
      },
    );
  }

  Widget _expenseList() {
    if (_expenses.isEmpty) {
      return const Center(
        child: Text(
            'No expenses yet.\nOpen a property to log expenses.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: Color(0xFF9CA3AF),
                height: 1.6)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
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
              Text('\$${e.amount.toStringAsFixed(2)}',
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
