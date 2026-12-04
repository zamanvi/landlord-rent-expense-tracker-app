import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/models.dart';

class StorageService {
  static const _templatesBox   = 'templates';
  static const _inspectionsBox = 'inspections';
  static const _propertiesBox  = 'properties';
  static const _paymentsBox    = 'rent_payments';
  static const _expensesBox    = 'expenses';
  static const _settingsBox    = 'settings';

  static Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox(_templatesBox);
    await Hive.openBox(_inspectionsBox);
    await Hive.openBox(_propertiesBox);
    await Hive.openBox(_paymentsBox);
    await Hive.openBox(_expensesBox);
    await Hive.openBox(_settingsBox);
    await _seedDefaultTemplates();
  }

  static Box get _templates   => Hive.box(_templatesBox);
  static Box get _inspections => Hive.box(_inspectionsBox);
  static Box get _properties  => Hive.box(_propertiesBox);
  static Box get _payments    => Hive.box(_paymentsBox);
  static Box get _expenses    => Hive.box(_expensesBox);
  static Box get _settings    => Hive.box(_settingsBox);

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

  static Future<void> saveProperty(Property p) =>
      _properties.put(p.id, p.toJson());

  static Future<void> deleteProperty(String id) => _properties.delete(id);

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

  static Future<void> savePayment(RentPayment p) =>
      _payments.put(p.id, p.toJson());

  static Future<void> deletePayment(String id) => _payments.delete(id);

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

  static Future<void> saveExpense(Expense e) =>
      _expenses.put(e.id, e.toJson());

  static Future<void> deleteExpense(String id) => _expenses.delete(id);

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
            p.status == PaymentStatus.paid &&
            p.paidDate != null &&
            p.paidDate!.year == now.year &&
            p.paidDate!.month == now.month)
        .fold(0.0, (sum, p) => sum + p.amount);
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

    // Restore properties
    final props = json['properties'] as List? ?? [];
    for (final p in props) {
      final prop = Property.fromJson(p as Map<String, dynamic>);
      await _properties.put(prop.id, prop);
    }

    // Restore payments
    final payments = json['payments'] as List? ?? [];
    for (final p in payments) {
      final pay = RentPayment.fromJson(p as Map<String, dynamic>);
      await _payments.put(pay.id, pay);
    }

    // Restore expenses
    final expenses = json['expenses'] as List? ?? [];
    for (final e in expenses) {
      final exp = Expense.fromJson(e as Map<String, dynamic>);
      await _expenses.put(exp.id, exp);
    }

    // Restore inspections
    final inspections = json['inspections'] as List? ?? [];
    for (final i in inspections) {
      final ins = Inspection.fromJson(i as Map<String, dynamic>);
      await _inspections.put(ins.id, ins);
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
