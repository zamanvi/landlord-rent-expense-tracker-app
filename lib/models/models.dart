// ─────────────────────────────────────────────
// LANDLORD APP — DATA MODELS
// ─────────────────────────────────────────────

// ══════════════════════════════════════════════
// 1. PROPERTY
// ══════════════════════════════════════════════
class Property {
  final String id;
  String nickname;      // e.g. "123 Main St #2"
  String address;
  String city;
  String state;
  String zip;
  double monthlyRent;
  int rentDueDayOfMonth; // 1–28
  String notes;


  Property({
    required this.id,
    required this.nickname,
    required this.address,
    this.city = '',
    this.state = '',
    this.zip = '',
    this.monthlyRent = 0.0,
    this.rentDueDayOfMonth = 1,
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'nickname': nickname,
        'address': address,
        'city': city,
        'state': state,
        'zip': zip,
        'monthlyRent': monthlyRent,
        'rentDueDayOfMonth': rentDueDayOfMonth,
        'notes': notes,
      };

  factory Property.fromJson(Map<String, dynamic> j) => Property(
        id: j['id'],
        nickname: j['nickname'] ?? '',
        address: j['address'] ?? '',
        city: j['city'] ?? '',
        state: j['state'] ?? '',
        zip: j['zip'] ?? '',
        monthlyRent: (j['monthlyRent'] ?? 0).toDouble(),
        rentDueDayOfMonth: j['rentDueDayOfMonth'] ?? 1,
        notes: j['notes'] ?? '',
      );
}

// ══════════════════════════════════════════════
// 2. RENT PAYMENT
// ══════════════════════════════════════════════
enum PaymentStatus { paid, late, missed }

class RentPayment {
  final String id;
  final String propertyId;
  double amount;
  DateTime dueDate;
  DateTime? paidDate;
  PaymentStatus status;
  String notes;
  double? amountPaid;        // null = paid in full (or nothing paid yet)
  String method;             // Cash, Check, Zelle, Other
  double lateFee;            // fee added on top of the rent
  String? receiptPhotoPath;

  bool get isPaid => status == PaymentStatus.paid;

  /// Total owed for this month: rent plus any late fee.
  double get totalDue => amount + lateFee;

  /// Money actually received so far.
  double get received =>
      amountPaid ?? (status == PaymentStatus.paid ? totalDue : 0);

  double get balance {
    final b = totalDue - received;
    return b < 0 ? 0 : b;
  }

  bool get isPartial => received > 0 && balance > 0.009;

  RentPayment({
    required this.id,
    required this.propertyId,
    required this.amount,
    required this.dueDate,
    this.paidDate,
    this.status = PaymentStatus.missed,
    this.notes = '',
    this.amountPaid,
    this.method = 'Cash',
    this.lateFee = 0,
    this.receiptPhotoPath,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'propertyId': propertyId,
        'amount': amount,
        'dueDate': dueDate.toIso8601String(),
        'paidDate': paidDate?.toIso8601String(),
        'status': status.name,
        'notes': notes,
        'amountPaid': amountPaid,
        'method': method,
        'lateFee': lateFee,
        'receiptPhotoPath': receiptPhotoPath,
      };

  factory RentPayment.fromJson(Map<String, dynamic> j) => RentPayment(
        id: j['id'],
        propertyId: j['propertyId'],
        amount: (j['amount'] ?? 0).toDouble(),
        dueDate: DateTime.parse(j['dueDate']),
        paidDate: j['paidDate'] != null ? DateTime.parse(j['paidDate']) : null,
        status: PaymentStatus.values.firstWhere(
          (e) => e.name == j['status'],
          orElse: () => PaymentStatus.missed,
        ),
        notes: j['notes'] ?? '',
        amountPaid: j['amountPaid'] == null
            ? null
            : (j['amountPaid'] as num).toDouble(),
        method: j['method'] ?? 'Cash',
        lateFee: ((j['lateFee'] ?? 0) as num).toDouble(),
        receiptPhotoPath: j['receiptPhotoPath'],
      );
}

const kPaymentMethods = ['Cash', 'Check', 'Zelle', 'Venmo', 'Other'];

// ══════════════════════════════════════════════
// 3. EXPENSE
// IRS Schedule E categories for US landlords
// ══════════════════════════════════════════════
enum ExpenseCategory {
  advertising,
  insurance,
  legalProfessional,
  management,
  mortgage,
  repairs,
  supplies,
  taxes,
  utilities,
  depreciation,
  other,
}

extension ExpenseCategoryLabel on ExpenseCategory {
  String get label {
    switch (this) {
      case ExpenseCategory.advertising:    return 'Advertising';
      case ExpenseCategory.insurance:      return 'Insurance';
      case ExpenseCategory.legalProfessional: return 'Legal & Professional';
      case ExpenseCategory.management:     return 'Management Fees';
      case ExpenseCategory.mortgage:       return 'Mortgage Interest';
      case ExpenseCategory.repairs:        return 'Repairs & Maintenance';
      case ExpenseCategory.supplies:       return 'Supplies';
      case ExpenseCategory.taxes:          return 'Taxes';
      case ExpenseCategory.utilities:      return 'Utilities';
      case ExpenseCategory.depreciation:   return 'Depreciation';
      case ExpenseCategory.other:          return 'Other';
    }
  }
}

class Expense {
  final String id;
  final String propertyId;
  String description;
  double amount;
  ExpenseCategory category;
  DateTime date;
  String? receiptPhotoPath;
  String notes;


  Expense({
    required this.id,
    required this.propertyId,
    required this.description,
    required this.amount,
    required this.category,
    required this.date,
    this.receiptPhotoPath,
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'propertyId': propertyId,
        'description': description,
        'amount': amount,
        'category': category.name,
        'date': date.toIso8601String(),
        'receiptPhotoPath': receiptPhotoPath,
        'notes': notes,
      };

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
        id: j['id'],
        propertyId: j['propertyId'],
        description: j['description'] ?? '',
        amount: (j['amount'] ?? 0).toDouble(),
        category: ExpenseCategory.values.firstWhere(
          (e) => e.name == j['category'],
          orElse: () => ExpenseCategory.other,
        ),
        date: DateTime.parse(j['date']),
        receiptPhotoPath: j['receiptPhotoPath'],
        notes: j['notes'] ?? '',
      );
}

// ══════════════════════════════════════════════
// 4. INSPECTION (বিদ্যমান — অপরিবর্তিত)
// ══════════════════════════════════════════════
class ChecklistTemplate {
  final String id;
  String name;
  List<String> items;

  ChecklistTemplate({required this.id, required this.name, required this.items});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'items': items};

  factory ChecklistTemplate.fromJson(Map<String, dynamic> json) => ChecklistTemplate(
        id: json['id'],
        name: json['name'],
        items: List<String>.from(json['items']),
      );
}

enum ItemStatus { pass, fail, na }

class InspectionItem {
  String label;
  ItemStatus status;
  String note;

  InspectionItem({required this.label, this.status = ItemStatus.na, this.note = ''});

  Map<String, dynamic> toJson() => {'label': label, 'status': status.name, 'note': note};

  factory InspectionItem.fromJson(Map<String, dynamic> json) => InspectionItem(
        label: json['label'],
        status: ItemStatus.values.firstWhere(
          (e) => e.name == json['status'],
          orElse: () => ItemStatus.na,
        ),
        note: json['note'] ?? '',
      );
}

class Inspection {
  final String id;
  String templateName;
  String propertyId;    // linked to Property (optional for legacy data)
  String clientName;
  String propertyAddress;
  DateTime date;
  List<InspectionItem> items;
  List<String> photoPaths;
  String? signaturePath;
  String generalNotes;

  Inspection({
    required this.id,
    required this.templateName,
    this.propertyId = '',
    required this.clientName,
    required this.propertyAddress,
    required this.date,
    required this.items,
    this.photoPaths = const [],
    this.signaturePath,
    this.generalNotes = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'templateName': templateName,
        'propertyId': propertyId,
        'clientName': clientName,
        'propertyAddress': propertyAddress,
        'date': date.toIso8601String(),
        'items': items.map((e) => e.toJson()).toList(),
        'photoPaths': photoPaths,
        'signaturePath': signaturePath,
        'generalNotes': generalNotes,
      };

  factory Inspection.fromJson(Map<String, dynamic> json) => Inspection(
        id: json['id'],
        templateName: json['templateName'],
        propertyId: json['propertyId'] ?? '',
        clientName: json['clientName'],
        propertyAddress: json['propertyAddress'],
        date: DateTime.parse(json['date']),
        items: (json['items'] as List)
            .map((e) => InspectionItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        photoPaths: List<String>.from(json['photoPaths'] ?? []),
        signaturePath: json['signaturePath'],
        generalNotes: json['generalNotes'] ?? '',
      );
}

// ══════════════════════════════════════════════
// 5. BRANDING SETTINGS (বিদ্যমান — অপরিবর্তিত)
// ══════════════════════════════════════════════
class BrandingSettings {
  String companyName;
  String contactInfo;
  String terms;
  String? logoPath;

  BrandingSettings({
    this.companyName = '',
    this.contactInfo = '',
    this.terms = '',
    this.logoPath,
  });

  Map<String, dynamic> toJson() => {
        'companyName': companyName,
        'contactInfo': contactInfo,
        'terms': terms,
        'logoPath': logoPath,
      };

  factory BrandingSettings.fromJson(Map<String, dynamic> json) => BrandingSettings(
        companyName: json['companyName'] ?? '',
        contactInfo: json['contactInfo'] ?? '',
        terms: json['terms'] ?? '',
        logoPath: json['logoPath'],
      );
}

// ══════════════════════════════════════════════
// 6. APP SETTINGS
// ══════════════════════════════════════════════
class AppSettings {
  bool isPro;
  String proExpiryDate; // ISO8601 or '' for lifetime
  DateTime? lastBackupDate;
  bool autoRent;          // create each month's rent entry automatically
  int graceDays;          // late fee starts this many days after the due date
  String lateFeeType;     // 'none' | 'flat' | 'percent'
  double lateFeeValue;    // dollars for flat, percent of rent for percent
  bool appLockEnabled;
  String pinHash;         // salted hash, never the PIN itself
  bool autoBackup;        // weekly Google Drive backup (Pro)

  AppSettings({
    this.isPro = false,
    this.proExpiryDate = '',
    this.lastBackupDate,
    this.autoRent = true,
    this.graceDays = 3,
    this.lateFeeType = 'none',
    this.lateFeeValue = 0,
    this.appLockEnabled = false,
    this.pinHash = '',
    this.autoBackup = false,
  });

  Map<String, dynamic> toJson() => {
        'isPro': isPro,
        'proExpiryDate': proExpiryDate,
        'lastBackupDate': lastBackupDate?.toIso8601String(),
        'autoRent': autoRent,
        'graceDays': graceDays,
        'lateFeeType': lateFeeType,
        'lateFeeValue': lateFeeValue,
        'appLockEnabled': appLockEnabled,
        'pinHash': pinHash,
        'autoBackup': autoBackup,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        isPro: j['isPro'] ?? false,
        proExpiryDate: j['proExpiryDate'] ?? '',
        lastBackupDate: j['lastBackupDate'] != null
            ? DateTime.tryParse(j['lastBackupDate'])
            : null,
        autoRent: j['autoRent'] ?? true,
        graceDays: j['graceDays'] ?? 3,
        lateFeeType: j['lateFeeType'] ?? 'none',
        lateFeeValue: ((j['lateFeeValue'] ?? 0) as num).toDouble(),
        appLockEnabled: j['appLockEnabled'] ?? false,
        pinHash: j['pinHash'] ?? '',
        autoBackup: j['autoBackup'] ?? false,
      );
}


// ══════════════════════════════════════════════
// 7. TENANT
// ══════════════════════════════════════════════
class Tenant {
  final String id;
  String propertyId;
  String name;
  String phone;
  String email;
  String notes;

  Tenant({
    required this.id,
    required this.propertyId,
    required this.name,
    this.phone = '',
    this.email = '',
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'propertyId': propertyId,
        'name': name,
        'phone': phone,
        'email': email,
        'notes': notes,
      };

  factory Tenant.fromJson(Map<String, dynamic> j) => Tenant(
        id: j['id'],
        propertyId: j['propertyId'] ?? '',
        name: j['name'] ?? '',
        phone: j['phone'] ?? '',
        email: j['email'] ?? '',
        notes: j['notes'] ?? '',
      );
}

// ══════════════════════════════════════════════
// 8. LEASE
// ══════════════════════════════════════════════
class Lease {
  final String id;
  String propertyId;
  DateTime startDate;
  DateTime endDate;
  double monthlyRent;
  String notes;

  Lease({
    required this.id,
    required this.propertyId,
    required this.startDate,
    required this.endDate,
    this.monthlyRent = 0,
    this.notes = '',
  });

  int get daysLeft {
    final n = DateTime.now();
    return DateTime(endDate.year, endDate.month, endDate.day)
        .difference(DateTime(n.year, n.month, n.day))
        .inDays;
  }
  bool get isExpired => endDate.isBefore(DateTime.now());

  Map<String, dynamic> toJson() => {
        'id': id,
        'propertyId': propertyId,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'monthlyRent': monthlyRent,
        'notes': notes,
      };

  factory Lease.fromJson(Map<String, dynamic> j) => Lease(
        id: j['id'],
        propertyId: j['propertyId'] ?? '',
        startDate: DateTime.parse(j['startDate']),
        endDate: DateTime.parse(j['endDate']),
        monthlyRent: ((j['monthlyRent'] ?? 0) as num).toDouble(),
        notes: j['notes'] ?? '',
      );
}

// ══════════════════════════════════════════════
// 9. SECURITY DEPOSIT LEDGER ENTRY
// type: received | returned | deduction
// ══════════════════════════════════════════════
class DepositEntry {
  final String id;
  String propertyId;
  String type;
  double amount;
  DateTime date;
  String reason;

  DepositEntry({
    required this.id,
    required this.propertyId,
    required this.type,
    required this.amount,
    required this.date,
    this.reason = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'propertyId': propertyId,
        'type': type,
        'amount': amount,
        'date': date.toIso8601String(),
        'reason': reason,
      };

  factory DepositEntry.fromJson(Map<String, dynamic> j) => DepositEntry(
        id: j['id'],
        propertyId: j['propertyId'] ?? '',
        type: j['type'] ?? 'received',
        amount: ((j['amount'] ?? 0) as num).toDouble(),
        date: DateTime.parse(j['date']),
        reason: j['reason'] ?? '',
      );
}
