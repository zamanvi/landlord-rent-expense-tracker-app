import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import '../main.dart';
import '../models/models.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import 'paywall_screen.dart';

/// Tenant, lease and security deposit for one property.
/// Tenant and lease dates are free. Lease renewal reminders and the deposit
/// ledger are Pro.
class PropertyTenantTab extends StatefulWidget {
  final Property property;
  const PropertyTenantTab({super.key, required this.property});

  @override
  State<PropertyTenantTab> createState() => _PropertyTenantTabState();
}

class _PropertyTenantTabState extends State<PropertyTenantTab> {
  final _money = NumberFormat.currency(symbol: '\$', decimalDigits: 2);
  final _date = DateFormat('MMM d, y');

  List<Tenant> _tenants = [];
  Lease? _lease;
  List<DepositEntry> _deposits = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final id = widget.property.id;
    setState(() {
      _tenants = StorageService.getTenants(propertyId: id);
      final leases = StorageService.getLeases(propertyId: id);
      _lease = leases.isEmpty ? null : leases.first;
      _deposits = StorageService.getDeposits(propertyId: id);
    });
  }

  Future<void> _openPaywall() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const PaywallScreen()));
    if (mounted) _load();
  }

  // ── TENANT ─────────────────────────────────
  Future<void> _editTenant([Tenant? existing]) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final phone = TextEditingController(text: existing?.phone ?? '');
    final email = TextEditingController(text: existing?.email ?? '');
    final notes = TextEditingController(text: existing?.notes ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Tenant' : 'Edit Tenant'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Name')),
            TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone')),
            TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email')),
            TextField(
                controller: notes,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Notes')),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    final t = Tenant(
      id: existing?.id ?? const Uuid().v4(),
      propertyId: widget.property.id,
      name: name.text.trim(),
      phone: phone.text.trim(),
      email: email.text.trim(),
      notes: notes.text.trim(),
    );
    await StorageService.saveTenant(t);
    _load();
  }

  Future<void> _call(String phone) async {
    await launchUrl(Uri(scheme: 'tel', path: phone));
  }

  // ── LEASE ──────────────────────────────────
  Future<void> _editLease() async {
    final existing = _lease;
    DateTime start = existing?.startDate ?? DateTime.now();
    DateTime end =
        existing?.endDate ?? DateTime.now().add(const Duration(days: 365));
    final rent = TextEditingController(
        text: (existing?.monthlyRent ?? widget.property.monthlyRent)
            .toStringAsFixed(0));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(existing == null ? 'Add Lease' : 'Edit Lease'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            OutlinedButton(
              onPressed: () async {
                final d = await showDatePicker(
                    context: ctx,
                    initialDate: start,
                    firstDate: DateTime(2015),
                    lastDate: DateTime(2045));
                if (d != null) setD(() => start = d);
              },
              child: Text('Start: ${_date.format(start)}'),
            ),
            OutlinedButton(
              onPressed: () async {
                final d = await showDatePicker(
                    context: ctx,
                    initialDate: end,
                    firstDate: DateTime(2015),
                    lastDate: DateTime(2045));
                if (d != null) setD(() => end = d);
              },
              child: Text('End: ${_date.format(end)}'),
            ),
            TextField(
              controller: rent,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Monthly rent (\$)'),
            ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (!end.isAfter(start)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('End date must be after start')));
      }
      return;
    }
    final l = Lease(
      id: existing?.id ?? const Uuid().v4(),
      propertyId: widget.property.id,
      startDate: start,
      endDate: end,
      monthlyRent: double.tryParse(rent.text.trim()) ?? 0,
    );
    await StorageService.saveLease(l);
    if (StorageService.isPro) {
      await NotificationService.scheduleLeaseReminders(
          lease: l, property: widget.property);
    }
    _load();
  }

  // ── DEPOSIT ────────────────────────────────
  Future<void> _addDeposit() async {
    String type = 'received';
    final amount = TextEditingController();
    final reason = TextEditingController();
    DateTime date = DateTime.now();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Deposit Entry'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // Chips wrap to a second line instead of cutting words in half.
              Wrap(
                spacing: 8,
                children: [
                  for (final o in const [
                    ['received', 'Received'],
                    ['returned', 'Returned'],
                    ['deduction', 'Deduction'],
                  ])
                    ChoiceChip(
                      label: Text(o[1]),
                      selected: type == o[0],
                      onSelected: (_) => setD(() => type = o[0]),
                    ),
                ],
              ),
              TextField(
                controller: amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount (\$)'),
              ),
              TextField(
                controller: reason,
                decoration:
                    const InputDecoration(labelText: 'Reason / note'),
              ),
              OutlinedButton(
                onPressed: () async {
                  final d = await showDatePicker(
                      context: ctx,
                      initialDate: date,
                      firstDate: DateTime(2015),
                      lastDate: DateTime(2045));
                  if (d != null) setD(() => date = d);
                },
                child: Text(_date.format(date)),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    final value = double.tryParse(amount.text.trim()) ?? 0;
    if (ok != true || value <= 0) return;
    await StorageService.saveDeposit(DepositEntry(
      id: const Uuid().v4(),
      propertyId: widget.property.id,
      type: type,
      amount: value,
      date: date,
      reason: reason.text.trim(),
    ));
    _load();
  }

  // ── UI ─────────────────────────────────────
  Widget _card(String title, Widget child, {Widget? action}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        fontSize: 15)),
              ),
              if (action != null) action,
            ]),
            const SizedBox(height: 8),
            child,
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isPro = StorageService.isPro;
    final lease = _lease;
    final held = StorageService.depositHeld(widget.property.id);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(
          'Tenant',
          _tenants.isEmpty
              ? const Text('No tenant added yet.',
                  style: TextStyle(color: Color(0xFF9CA3AF)))
              : Column(
                  children: _tenants
                      .map((t) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(t.name),
                            subtitle: Text([t.phone, t.email]
                                .where((e) => e.isNotEmpty)
                                .join('  •  ')),
                            onTap: () => _editTenant(t),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (t.phone.isNotEmpty)
                                  IconButton(
                                    icon: const Icon(Icons.call,
                                        color: kPrimary),
                                    onPressed: () => _call(t.phone),
                                  ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () async {
                                    await StorageService.deleteTenant(t.id);
                                    _load();
                                  },
                                ),
                              ],
                            ),
                          ))
                      .toList(),
                ),
          action: TextButton.icon(
            onPressed: () => _editTenant(),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add'),
          ),
        ),
        _card(
          'Lease',
          lease == null
              ? const Text('No lease added yet.',
                  style: TextStyle(color: Color(0xFF9CA3AF)))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${_date.format(lease.startDate)}  →  '
                        '${_date.format(lease.endDate)}'),
                    Text('Rent ${_money.format(lease.monthlyRent)} / month'),
                    const SizedBox(height: 4),
                    Text(
                      lease.isExpired
                          ? 'Expired ${-lease.daysLeft} days ago'
                          : '${lease.daysLeft} days left',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: lease.isExpired
                            ? const Color(0xFFDC2626)
                            : lease.daysLeft <= 60
                                ? kAmber
                                : kPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (isPro)
                      const Text(
                          'Renewal reminders on: 60 and 30 days before the end.',
                          style: TextStyle(
                              fontSize: 12, color: Color(0xFF6B7280)))
                    else
                      GestureDetector(
                        onTap: _openPaywall,
                        child: const Text(
                            'Renewal reminders are a Pro feature. Tap to upgrade.',
                            style: TextStyle(fontSize: 12, color: kPrimary)),
                      ),
                  ],
                ),
          action: TextButton.icon(
            onPressed: _editLease,
            icon: Icon(lease == null ? Icons.add : Icons.edit, size: 18),
            label: Text(lease == null ? 'Add' : 'Edit'),
          ),
        ),
        _card(
          'Security Deposit  (Pro)',
          !isPro
              ? GestureDetector(
                  onTap: _openPaywall,
                  child: const Text(
                      'Track deposit received, returned and deductions. '
                      'Tap to upgrade.',
                      style: TextStyle(color: kPrimary)),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Held: ${_money.format(held)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 16)),
                    ..._deposits.map((d) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                              '${d.type[0].toUpperCase()}${d.type.substring(1)}'
                              '  ${_money.format(d.amount)}'),
                          subtitle: Text(
                              '${_date.format(d.date)}'
                              '${d.reason.isEmpty ? '' : '  •  ${d.reason}'}'),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, size: 20),
                            onPressed: () async {
                              await StorageService.deleteDeposit(d.id);
                              _load();
                            },
                          ),
                        )),
                  ],
                ),
          action: isPro
              ? TextButton.icon(
                  onPressed: _addDeposit,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                )
              : null,
        ),
      ],
    );
  }
}
