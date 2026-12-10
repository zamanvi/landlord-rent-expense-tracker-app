import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/models.dart';
import 'notification_service.dart';
import 'widget_service.dart';

class StorageService {
  static const _templatesBox   = 'templates';
  static const _inspectionsBox = 'inspections';
  static const _propertiesBox  = 'properties';
  static const _paymentsBox    = 'rent_payments';
  static const _expensesBox    = 'expenses';
  static const _settingsBox    = 'settings';
  static const _tenantsBox     = 'tenants';
  static const _leasesBox      = 'leases';
  static const _depositsBox    = 'deposits';

  static Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox(_templatesBox);
    await Hive.openBox(_inspectionsBox);
    await Hive.openBox(_propertiesBox);
    await Hive.openBox(_paymentsBox);
    await Hive.openBox(_expensesBox);
    await Hive.openBox(_settingsBox);
    await Hive.openBox(_tenantsBox);
    await Hive.openBox(_leasesBox);
    await Hive.openBox(_depositsBox);
    await _seedDefaultTemplates();
  }

  static Box get _templates   => Hive.box(_templatesBox);
  static Box get _inspections => Hive.box(_inspectionsBox);
  static Box get _properties  => Hive.box(_propertiesBox);
  static Box get _payments    => Hive.box(_paymentsBox);
  static Box get _expenses    => Hive.box(_expensesBox);
  static Box get _settings    => Hive.box(_settingsBox);
  static Box get _tenants     => Hive.box(_tenantsBox);
  static Box get _leases      => Hive.box(_leasesBox);
  static Box get _deposits    => Hive.box(_depositsBox);

  // ─── DEFAULT TEMPLATES ───────────────────────
  static Future<void> _seedDefaultTemplates() async {
    if (_templates.isNotEmpty) return;
    final defaults = [
      ChecklistTemplate(id: 'move_in_out', name: 'Move-In / Move-Out', items: [
        'Walls & Paint', 'Flooring', 'Windows & Screens', 'Doors & Locks',
        'Kitchen Appliances', 'Plumbing Fixtures', 'Electrical Outlets',
        'Smoke Detectors', 'Overall Cleanliness',
      ]),
      ChecklistTemplate(id: 'hvac', name: 'HVAC Maintenance', items: [
        'Air Filter Condition', 'Thermostat Operation', 'Refrigerant Lines',
        'Condenser Coil', 'Evaporator Coil', 'Ductwork',
        'Condensate Drain Line', 'Electrical Connections', 'Airflow Test',
      ]),
      ChecklistTemplate(id: 'roof', name: 'Roof Inspection', items: [
        'Shingles / Tiles Condition', 'Flashing', 'Gutters & Downspouts',
        'Chimney', 'Roof Vents', 'Signs of Leaks', 'Structural Sagging',
      ]),
      ChecklistTemplate(id: 'electrical', name: 'Electrical Safety', items: [
        'Panel Condition', 'Breakers Labeled', 'GFCI Outlets',
        'Wiring Condition', 'Grounding', 'Fixture Condition', 'Exposed Wiring',
      ]),
    ];
    for (final t in defaults) {
      await _templates.put(t.id, t.toJson());
    }
  }

  // ─── TEMPLATES ───────────────────────────────
  static List<ChecklistTemplate> getTemplates() => _templates.values
      .map((e) => ChecklistTemplate.fromJson(Map<String, dynamic>.from(e)))
      .toList();

  static Future<void> saveTemplate(ChecklistTemplate t) =>
      _templates.put(t.id, t.toJson());

  static Future<void> deleteTemplate(String id) => _templates.delete(id);

  // ─── INSPECTIONS ─────────────────────────────
  static List<Inspection> getInspections() => _inspections.values
      .map((e) => Inspection.fromJson(Map<String, dynamic>.from(e)))
      .toList()
    ..sort((a, b) => b.date.compareTo(a.date));

  static Future<void> saveInspection(Inspection i) =>
      _inspections.put(i.id, i.toJson());

  static Future<void> deleteInspection(String id) => _inspections.delete(id);

  // ─── PROPERTIES ──────────────────────────────
  static List<Property> getProperties() => _properties.values
      .map((e) => Property.fromJson(Map<String, dynamic>.from(e)))
      .toList();

  /// Bumped after any rent, expense or property change so screens kept alive
  /// in the bottom tabs (like Payments) can reload their lists.
  static final ValueNotifier<int> dataChanged = ValueNotifier<int>(0);
  static void _changed() => dataChanged.value++;

  static Future<void> saveProperty(Property p) async {
    await _properties.put(p.id, p.toJson());
    // A new or edited property gets this month's rent entry right away.
    await generateMonthlyRent();
    _changed();
  }

  /// Deletes a property and everything that belongs to it.
  static Future<void> deleteProperty(String id) async {
    for (final p in getPayments(propertyId: id)) {
      await _payments.delete(p.id);
    }
    for (final e in getExpenses(propertyId: id)) {
      await _expenses.delete(e.id);
    }
    for (final t in getTenants(propertyId: id)) {
      await _tenants.delete(t.id);
    }
    for (final l in getLeases(propertyId: id)) {
      await _leases.delete(l.id);
    }
    for (final d in getDeposits(propertyId: id)) {
      await _deposits.delete(d.id);
    }
    for (final i in getInspections().where((i) => i.propertyId == id)) {
      await _inspections.delete(i.id);
    }
    await _properties.delete(id);
    WidgetService.updateWidget();
    _changed();
  }

  static int get propertyCount => _properties.length;

  // ─── RENT PAYMENTS ───────────────────────────
  static List<RentPayment> getPayments({String? propertyId}) {
    final all = _payments.values
        .map((e) => RentPayment.fromJson(Map<String, dynamic>.from(e)))
        .toList()
      ..sort((a, b) => b.dueDate.compareTo(a.dueDate));
    if (propertyId != null) {
      return all.where((p) => p.propertyId == propertyId).toList();
    }
    return all;
  }

  static Future<void> savePayment(RentPayment p) async {
    await _payments.put(p.id, p.toJson());
    // A paid month must not keep its reminder or overdue alert.
    if (p.status == PaymentStatus.paid) {
      try {
        await NotificationService.cancelPaymentNotification(p.id);
      } catch (_) {}
    }
    WidgetService.updateWidget();
    _changed();
  }

  static const _skippedAutoKey = 'skipped_auto_rent';
  static Set<String> get _skippedAuto =>
      ((_settings.get(_skippedAutoKey) as List?)?.cast<String>() ??
              const <String>[])
          .toSet();

  static Future<void> deletePayment(String id) async {
    // An auto-made entry that the landlord deletes must not come back at the
    // next app start, so its id is remembered.
    if (id.startsWith('auto_')) {
      await _settings.put(_skippedAutoKey, (_skippedAuto..add(id)).toList());
    }
    await _payments.delete(id);
    WidgetService.updateWidget();
    _changed();
  }

  // ─── EXPENSES ────────────────────────────────
  static List<Expense> getExpenses({String? propertyId}) {
    final all = _expenses.values
        .map((e) => Expense.fromJson(Map<String, dynamic>.from(e)))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    if (propertyId != null) {
      return all.where((e) => e.propertyId == propertyId).toList();
    }
    return all;
  }

  static Future<void> saveExpense(Expense e) async {
    await _expenses.put(e.id, e.toJson());
    _changed();
  }

  static Future<void> deleteExpense(String id) async {
    await _expenses.delete(id);
    _changed();
  }

  // ─── TENANTS ─────────────────────────────────
  static List<Tenant> getTenants({String? propertyId}) {
    final all = _tenants.values
        .map((e) => Tenant.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (propertyId != null) {
      return all.where((t) => t.propertyId == propertyId).toList();
    }
    return all;
  }

  static Future<void> saveTenant(Tenant t) => _tenants.put(t.id, t.toJson());
  static Future<void> deleteTenant(String id) => _tenants.delete(id);

  // ─── LEASES ──────────────────────────────────
  static List<Lease> getLeases({String? propertyId}) {
    final all = _leases.values
        .map((e) => Lease.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList()
      ..sort((a, b) => b.endDate.compareTo(a.endDate));
    if (propertyId != null) {
      return all.where((l) => l.propertyId == propertyId).toList();
    }
    return all;
  }

  static Future<void> saveLease(Lease l) => _leases.put(l.id, l.toJson());
  static Future<void> deleteLease(String id) => _leases.delete(id);

  // ─── SECURITY DEPOSITS ───────────────────
  static List<DepositEntry> getDeposits({String? propertyId}) {
    final all = _deposits.values
        .map((e) => DepositEntry.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    if (propertyId != null) {
      return all.where((d) => d.propertyId == propertyId).toList();
    }
    return all;
  }

  static Future<void> saveDeposit(DepositEntry d) =>
      _deposits.put(d.id, d.toJson());
  static Future<void> deleteDeposit(String id) => _deposits.delete(id);

  /// Deposit still held for a property: received minus returned and deductions.
  static double depositHeld(String propertyId) {
    double held = 0;
    for (final d in getDeposits(propertyId: propertyId)) {
      held += d.type == 'received' ? d.amount : -d.amount;
    }
    return held;
  }

  // ─── BRANDING ────────────────────────────────
  static BrandingSettings getBranding() {
    final raw = _settings.get('branding');
    if (raw == null) return BrandingSettings();
    return BrandingSettings.fromJson(Map<String, dynamic>.from(raw));
  }

  static Future<void> saveBranding(BrandingSettings b) =>
      _settings.put('branding', b.toJson());

  // ─── APP SETTINGS ────────────────────────────
  static AppSettings getAppSettings() {
    final raw = _settings.get('app_settings');
    if (raw == null) return AppSettings();
    return AppSettings.fromJson(Map<String, dynamic>.from(raw));
  }

  static Future<void> saveAppSettings(AppSettings s) =>
      _settings.put('app_settings', s.toJson());

  static bool get isPro => getAppSettings().isPro;

  /// Fires only when the 'app_settings' key changes (e.g. after a purchase).
  static ValueListenable<Box> get appSettingsListenable =>
      _settings.listenable(keys: const ['app_settings']);

  // ─── AUTO MONTHLY RENT (free) ────────────────
  /// Makes sure every property has a rent entry for this month, and for next
  /// month from the 25th on. Uses a fixed id, so running twice never duplicates.
  static Future<int> generateMonthlyRent() async {
    if (!getAppSettings().autoRent) return 0;
    final now = DateTime.now();
    final months = <DateTime>[DateTime(now.year, now.month, 1)];
    if (now.day >= 25) months.add(DateTime(now.year, now.month + 1, 1));

    final existing = _payments.keys.toSet();
    final skipped = _skippedAuto;
    int created = 0;
    for (final p in getProperties()) {
      if (p.monthlyRent <= 0) continue;
      for (final m in months) {
        final key =
            'auto_${p.id}_${m.year}${m.month.toString().padLeft(2, '0')}';
        if (existing.contains(key) || skipped.contains(key)) continue;
        // Skip if the landlord already added an entry for that month by hand.
        final manual = getPayments(propertyId: p.id).any((x) =>
            x.dueDate.year == m.year && x.dueDate.month == m.month);
        if (manual) continue;
        final lastDay = DateTime(m.year, m.month + 1, 0).day;
        final day = p.rentDueDayOfMonth.clamp(1, lastDay);
        await savePayment(RentPayment(
          id: key,
          propertyId: p.id,
          amount: p.monthlyRent,
          dueDate: DateTime(m.year, m.month, day),
          status: PaymentStatus.missed,
        ));
        created++;
      }
    }
    return created;
  }

  // ─── LATE FEE RULES (Pro) ────────────────────
  /// Adds the configured late fee to unpaid rent that is past its grace days.
  static Future<int> applyLateFees() async {
    final s = getAppSettings();
    if (!s.isPro || s.lateFeeType == 'none' || s.lateFeeValue <= 0) return 0;
    final cutoff = DateTime.now().subtract(Duration(days: s.graceDays));
    int changed = 0;
    for (final p in getPayments()) {
      if (p.status == PaymentStatus.paid || p.lateFee > 0) continue;
      if (!p.dueDate.isBefore(cutoff)) continue;
      p.lateFee = s.lateFeeType == 'percent'
          ? double.parse((p.amount * s.lateFeeValue / 100).toStringAsFixed(2))
          : s.lateFeeValue;
      p.status = PaymentStatus.late;
      await savePayment(p);
      changed++;
    }
    return changed;
  }

  // ─── DASHBOARD SUMMARY ───────────────────────
  /// "Needs Attention": overdue payments + due in ≤7 days
  static List<RentPayment> getNeedsAttention() {
    final now = DateTime.now();
    final in7 = now.add(const Duration(days: 7));
    return getPayments().where((p) {
      if (p.status == PaymentStatus.paid) return false;
      return p.dueDate.isBefore(in7);
    }).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

  /// Total rent collected this calendar month
  static double getMonthlyRentCollected() {
    final now = DateTime.now();
    return getPayments()
        .where((p) =>
            p.received > 0 &&
            p.paidDate != null &&
            p.paidDate!.year == now.year &&
            p.paidDate!.month == now.month)
        .fold(0.0, (sum, p) => sum + p.received);
  }


  // ─────────────────────────────────────────────────────────
  // BACKUP HELPERS
  // ─────────────────────────────────────────────────────────
  static List<RentPayment> getAllPayments() =>
      _payments.values.map((e) => RentPayment.fromJson(Map<String, dynamic>.from(e as Map))).toList();

  static List<Expense> getAllExpenses() =>
      _expenses.values.map((e) => Expense.fromJson(Map<String, dynamic>.from(e as Map))).toList();

  static List<Inspection> getAllInspections() =>
      _inspections.values.map((e) => Inspection.fromJson(Map<String, dynamic>.from(e as Map))).toList();

  static Future<void> restoreFromBackup(Map<String, dynamic> json) async {
    // Clear existing data
    await _properties.clear();
    await _payments.clear();
    await _expenses.clear();
    await _inspections.clear();
    await _tenants.clear();
    await _leases.clear();
    await _deposits.clear();

    for (final t in (json['tenants'] as List? ?? [])) {
      final x = Tenant.fromJson(Map<String, dynamic>.from(t as Map));
      await _tenants.put(x.id, x.toJson());
    }
    for (final l in (json['leases'] as List? ?? [])) {
      final x = Lease.fromJson(Map<String, dynamic>.from(l as Map));
      await _leases.put(x.id, x.toJson());
    }
    for (final d in (json['deposits'] as List? ?? [])) {
      final x = DepositEntry.fromJson(Map<String, dynamic>.from(d as Map));
      await _deposits.put(x.id, x.toJson());
    }

    // Restore properties
    final props = json['properties'] as List? ?? [];
    for (final p in props) {
      final prop = Property.fromJson(p as Map<String, dynamic>);
      await _properties.put(prop.id, prop.toJson());
    }

    // Restore payments
    final payments = json['payments'] as List? ?? [];
    for (final p in payments) {
      final pay = RentPayment.fromJson(p as Map<String, dynamic>);
      await _payments.put(pay.id, pay.toJson());
    }

    // Restore expenses
    final expenses = json['expenses'] as List? ?? [];
    for (final e in expenses) {
      final exp = Expense.fromJson(e as Map<String, dynamic>);
      await _expenses.put(exp.id, exp.toJson());
    }

    // Restore inspections
    final inspections = json['inspections'] as List? ?? [];
    for (final i in inspections) {
      final ins = Inspection.fromJson(i as Map<String, dynamic>);
      await _inspections.put(ins.id, ins.toJson());
    }
  }

  /// Total expenses this calendar month
  static double getMonthlyExpenses() {
    final now = DateTime.now();
    return getExpenses()
        .where((e) => e.date.year == now.year && e.date.month == now.month)
        .fold(0.0, (sum, e) => sum + e.amount);
  }
}
