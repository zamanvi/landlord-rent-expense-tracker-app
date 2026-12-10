import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../main.dart';
import '../models/models.dart';
import '../services/storage_service.dart';
import '../utils/format.dart';
import 'property_detail_screen.dart';
import 'paywall_screen.dart';

class PropertiesScreen extends StatefulWidget {
  const PropertiesScreen({super.key});

  @override
  State<PropertiesScreen> createState() => _PropertiesScreenState();
}

class _PropertiesScreenState extends State<PropertiesScreen> with RouteAware {
  List<Property> _properties = [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context) as PageRoute);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() => _refresh();

  void _refresh() =>
      setState(() => _properties = StorageService.getProperties());

  void _addProperty() {
    // Free tier: max 1 property
    final isPro = StorageService.isPro;
    if (!isPro && _properties.length >= 1) {
      _showUpgradeDialog();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AddPropertyScreen()),
    );
  }

  void _showUpgradeDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Upgrade to Pro',
            style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700)),
        content: const Text(
          'Free plan allows 1 property.\nUpgrade to Pro to manage unlimited properties.',
          style: TextStyle(fontFamily: 'Inter', fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Not Now'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(context); // close dialog
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PaywallScreen()),
              );
              if (mounted) _refresh(); // pick up isPro changes
            },
            child: const Text('Upgrade — \$5.99/mo'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Properties'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add Property',
            onPressed: _addProperty,
          ),
        ],
      ),
      body: _properties.isEmpty
          ? _buildEmpty()
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _properties.length,
              itemBuilder: (_, i) => _buildPropertyCard(_properties[i]),
            ),
      floatingActionButton: _properties.isEmpty
          ? null
          : FloatingActionButton.extended(
              backgroundColor: kPrimary,
              foregroundColor: Colors.white,
              onPressed: _addProperty,
              icon: const Icon(Icons.add),
              label: const Text('Add Property',
                  style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600)),
            ),
    );
  }

  Widget _buildPropertyCard(Property p) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => PropertyDetailScreen(property: p)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: kPrimary.withAlpha(20),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.apartment, color: kPrimary, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.nickname,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: Color(0xFF111827),
                      ),
                    ),
                    if (p.address.isNotEmpty)
                      Text(
                        p.address,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    money(p.monthlyRent),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: kPrimary,
                    ),
                  ),
                  const Text(
                    '/mo',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      color: Color(0xFF9CA3AF),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: Color(0xFF9CA3AF)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.apartment_outlined,
                size: 72, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            const Text(
              'No properties yet',
              style: TextStyle(
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: Color(0xFF374151),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add your first rental property\nto start tracking rent & expenses.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: Color(0xFF9CA3AF),
                height: 1.6,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _addProperty,
              icon: const Icon(Icons.add),
              label: const Text('Add Property'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// ADD PROPERTY FORM
// ─────────────────────────────────────────────
class AddPropertyScreen extends StatefulWidget {
  final Property? existing;
  const AddPropertyScreen({super.key, this.existing});

  @override
  State<AddPropertyScreen> createState() => _AddPropertyScreenState();
}

class _AddPropertyScreenState extends State<AddPropertyScreen> {
  final _formKey     = GlobalKey<FormState>();
  final _nicknameCtrl = TextEditingController();
  final _addressCtrl  = TextEditingController();
  final _cityCtrl     = TextEditingController();
  final _stateCtrl    = TextEditingController();
  final _zipCtrl      = TextEditingController();
  final _rentCtrl     = TextEditingController();
  final _notesCtrl    = TextEditingController();
  int _dueDayOfMonth  = 1;
  bool _saving        = false;

  @override
  void initState() {
    super.initState();
    if (widget.existing case final p?) {
      _nicknameCtrl.text = p.nickname;
      _addressCtrl.text  = p.address;
      _cityCtrl.text     = p.city;
      _stateCtrl.text    = p.state;
      _zipCtrl.text      = p.zip;
      _rentCtrl.text     = p.monthlyRent > 0 ? p.monthlyRent.toStringAsFixed(0) : '';
      _notesCtrl.text    = p.notes;
      _dueDayOfMonth     = p.rentDueDayOfMonth;
    }
  }

  @override
  void dispose() {
    for (final c in [_nicknameCtrl, _addressCtrl, _cityCtrl,
        _stateCtrl, _zipCtrl, _rentCtrl, _notesCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if ((double.tryParse(_rentCtrl.text.trim()) ?? 0) <= 0) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('No monthly rent'),
          content: const Text(
              'Without a monthly rent, rent entries are not created '
              'automatically for this property. Save anyway?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Add rent')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save anyway')),
          ],
        ),
      );
      if (go != true) return;
    }
    setState(() => _saving = true);
    final p = Property(
      id: widget.existing?.id ?? const Uuid().v4(),
      nickname: _nicknameCtrl.text.trim(),
      address:  _addressCtrl.text.trim(),
      city:     _cityCtrl.text.trim(),
      state:    _stateCtrl.text.trim(),
      zip:      _zipCtrl.text.trim(),
      monthlyRent: double.tryParse(_rentCtrl.text.trim()) ?? 0,
      rentDueDayOfMonth: _dueDayOfMonth,
      notes:    _notesCtrl.text.trim(),
    );
    await StorageService.saveProperty(p);
    // A brand new property whose due day has already passed this month would
    // show as Overdue at once. Ask what really happened, so the list is true.
    if (widget.existing == null && p.monthlyRent > 0 && mounted) {
      await _askThisMonth(p);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _askThisMonth(Property p) async {
    final now = DateTime.now();
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    final dueDay = p.rentDueDayOfMonth.clamp(1, lastDay);
    if (now.day <= dueDay) return; // not due yet, nothing to ask
    final entry = StorageService.getPayments(propertyId: p.id)
        .where((x) =>
            x.dueDate.year == now.year && x.dueDate.month == now.month)
        .firstOrNull;
    if (entry == null) return;
    final due = DateFormat('MMM d').format(entry.dueDate);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("This month's rent"),
        content: Text('Rent for ${p.nickname} was due $due. '
            'What is the status?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'skip'),
              child: const Text('Start next month')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'unpaid'),
              child: const Text('Not paid yet')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, 'paid'),
              child: const Text('Already paid')),
        ],
      ),
    );
    if (choice == 'paid') {
      entry.status = PaymentStatus.paid;
      entry.amountPaid = null;
      entry.paidDate = DateTime.now();
      await StorageService.savePayment(entry);
    } else if (choice == 'skip') {
      await StorageService.deletePayment(entry.id);
    }
    // 'unpaid' or dialog dismissed: leave it as it is, an honest Overdue.
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Property' : 'Add Property'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _field('Property Nickname *', _nicknameCtrl,
                hint: 'e.g. 123 Main St #2',
                validator: (v) => (v?.isEmpty ?? true) ? 'Required' : null),
            _field('Monthly Rent', _rentCtrl,
                hint: '1500',
                prefix: '\$ ',
                keyboardType: const TextInputType.numberWithOptions(decimal: true)),
            // Due day selector
            Row(
              children: [
                const Text('Rent due on day',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 14,
                        color: Color(0xFF374151))),
                const SizedBox(width: 12),
                DropdownButton<int>(
                  value: _dueDayOfMonth,
                  items: List.generate(28, (i) => i + 1)
                      .map((d) => DropdownMenuItem(
                            value: d,
                            child: Text('$d',
                                style: const TextStyle(fontFamily: 'Inter')),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _dueDayOfMonth = v!),
                  underline: const SizedBox(),
                  style: const TextStyle(
                      fontFamily: 'Inter', fontWeight: FontWeight.w600,
                      fontSize: 15, color: kPrimary),
                ),
                const Text(' of each month',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 14,
                        color: Color(0xFF374151))),
              ],
            ),
            const SizedBox(height: 16),
            _field('Street Address', _addressCtrl, hint: '456 Oak Ave'),
            Row(
              children: [
                Expanded(
                    flex: 5,
                    child: _field('City', _cityCtrl, hint: 'Chicago')),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: _field('State', _stateCtrl,
                      hint: 'IL',
                      capitalization: TextCapitalization.characters),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: _field('ZIP', _zipCtrl,
                      hint: '60601', keyboardType: TextInputType.number),
                ),
              ],
            ),
            _field('Notes', _notesCtrl,
                hint: 'Optional notes about this property', maxLines: 3),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : Text(isEdit ? 'Save Changes' : 'Add Property'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController ctrl, {
    String hint = '',
    String? Function(String?)? validator,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? prefix,
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: ctrl,
        validator: validator,
        keyboardType: keyboardType,
        textCapitalization: capitalization,
        maxLines: maxLines,
        style: const TextStyle(fontFamily: 'Inter', fontSize: 15),
        decoration: InputDecoration(
            labelText: label, hintText: hint, prefixText: prefix),
      ),
    );
  }
}
