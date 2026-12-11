import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/backup_service.dart';
import 'screens/app_lock.dart';
import 'screens/onboarding_screen.dart';
import 'services/storage_service.dart';
import 'services/notification_service.dart';
import 'services/purchase_service.dart';
import 'services/theme_service.dart';
import 'services/widget_service.dart';
import 'screens/reports_screen.dart';
import 'screens/home_screen.dart';
import 'screens/properties_screen.dart';
import 'screens/payments_screen.dart';
import 'screens/more_screen.dart';

// Deep Teal + Amber — brand colors
const kPrimary = Color(0xFF0F766E);
const kAmber   = Color(0xFFF59E0B);
const kBg      = Color(0xFFF6F7F9);

final RouteObserver<PageRoute> routeObserver = RouteObserver<PageRoute>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await StorageService.init();
  await NotificationService.initialize();
  await PurchaseService.initialize();
  await ThemeService().load();
  await WidgetService.initialize();

  // Monthly rent entries and late fees are ready before the first screen.
  try {
    await StorageService.generateMonthlyRent();
    await StorageService.applyLateFees();
    await WidgetService.updateWidget();
  } catch (e) {
    debugPrint('Rent automation failed: $e');
  }

  // Show onboarding only to brand-new users (no properties, never finished).
  var showOnboarding = false;
  try {
    final prefs = await SharedPreferences.getInstance();
    final done = prefs.getBool(kOnboardingKey) ?? false;
    showOnboarding = !done && StorageService.propertyCount == 0;
  } catch (_) {}

  runApp(LandlordApp(showOnboarding: showOnboarding));
  _setUpReminders();
}

/// Pro feature: rent reminders and overdue alerts. Runs after the first frame
/// so a permission dialog or an error never blocks app start.
Future<void> _setUpReminders() async {
  try {
    if (!StorageService.isPro) {
      await NotificationService.cancelAllNotifications();
      return;
    }
    if (!await NotificationService.hasPermission()) {
      await NotificationService.requestPermission();
    }
    await NotificationService.scheduleAllReminders();
    await NotificationService.scheduleAllLeaseReminders();
    await NotificationService.checkAndAlertOverdue();
    await _autoBackupIfDue();
  } catch (e) {
    debugPrint('Reminder setup failed: $e');
  }
}

/// Pro: weekly Google Drive backup when the user turned it on.
Future<void> _autoBackupIfDue() async {
  final s = StorageService.getAppSettings();
  if (!s.autoBackup) return;
  final last = s.lastBackupDate;
  final age = last == null ? null : DateTime.now().difference(last);
  if (age != null && age < const Duration(days: 7)) return;
  if (await BackupService.isSignedIn) {
    final r = await BackupService.backup();
    if (r.success) return;
  }
  // Could not back up: remind the user once the backup is clearly old.
  if (age != null && age > const Duration(days: 14)) {
    await NotificationService.showBackupReminder();
  }
}

class LandlordApp extends StatefulWidget {
  final bool showOnboarding;
  const LandlordApp({super.key, this.showOnboarding = false});

  @override
  State<LandlordApp> createState() => _LandlordAppState();
}

class _LandlordAppState extends State<LandlordApp> {
  final _themeService = ThemeService();

  @override
  void initState() {
    super.initState();
    _themeService.addListener(_onThemeChange);
  }

  @override
  void dispose() {
    _themeService.removeListener(_onThemeChange);
    super.dispose();
  }

  void _onThemeChange() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: kPrimary,
      primary: kPrimary,
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'Landlord Rent Expense Tracker',
      debugShowCheckedModeBanner: false,
      navigatorObservers: [routeObserver],
      themeMode: _themeService.mode,
      darkTheme: _buildDarkTheme(),
      theme: ThemeData(
        colorScheme: colorScheme,
        useMaterial3: true,
        fontFamily: 'Inter',
        scaffoldBackgroundColor: kBg,
        textTheme: const TextTheme(
          headlineSmall: TextStyle(fontWeight: FontWeight.w700, fontSize: 24, height: 1.25),
          titleLarge:    TextStyle(fontWeight: FontWeight.w600, fontSize: 20, height: 1.3),
          titleMedium:   TextStyle(fontWeight: FontWeight.w600, fontSize: 16, height: 1.3),
          bodyLarge:     TextStyle(fontWeight: FontWeight.w400, fontSize: 16, height: 1.4),
          bodyMedium:    TextStyle(fontWeight: FontWeight.w400, fontSize: 14, height: 1.4),
          bodySmall:     TextStyle(fontWeight: FontWeight.w400, fontSize: 12, height: 1.35),
          labelLarge:    TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        appBarTheme: AppBarTheme(
          centerTitle: false,
          elevation: 0,
          scrolledUnderElevation: 1,
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF111827),
          titleTextStyle: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w700,
            fontSize: 20,
            color: Color(0xFF111827),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: kPrimary, width: 1.6),
          ),
          hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
          labelStyle: TextStyle(color: Colors.grey.shade700, fontSize: 14),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          margin: const EdgeInsets.symmetric(vertical: 6),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: kPrimary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: kPrimary,
            side: const BorderSide(color: kPrimary),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
        ),
      ),
      builder: (context, child) =>
          AppLockGate(child: child ?? const SizedBox.shrink()),
      home: _Root(showOnboarding: widget.showOnboarding),
    );
  }
}

/// Shows onboarding once, then the main app.
class _Root extends StatefulWidget {
  final bool showOnboarding;
  const _Root({required this.showOnboarding});

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  late bool _onboarding = widget.showOnboarding;

  @override
  Widget build(BuildContext context) {
    if (_onboarding) {
      return OnboardingScreen(onDone: () => setState(() => _onboarding = false));
    }
    return const MainShell();
  }
}

ThemeData _buildDarkTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: kPrimary,
    primary: kPrimary,
    brightness: Brightness.dark,
  );
  return ThemeData(
    colorScheme: colorScheme,
    useMaterial3: true,
    fontFamily: 'Inter',
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF111827),
    cardTheme: CardThemeData(
      elevation: 0,
      color: const Color(0xFF1F2937),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFF374151)),
      ),
      margin: const EdgeInsets.symmetric(vertical: 6),
    ),
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      elevation: 0,
      backgroundColor: Color(0xFF1F2937),
      foregroundColor: Colors.white,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontWeight: FontWeight.w700,
        fontSize: 20,
        color: Colors.white,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF1F2937),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF374151)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF374151)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kPrimary, width: 1.6),
      ),
      hintStyle: const TextStyle(color: Color(0xFF6B7280), fontSize: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: kPrimary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
  );
}

// ─────────────────────────────────────────────
// MAIN SHELL — Bottom Navigation (4 tabs)
// ─────────────────────────────────────────────
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  static const _tabs = [
    HomeScreen(),
    PropertiesScreen(),
    PaymentsScreen(),
    MoreScreen(),
  ];

  static const _navItems = [
    BottomNavigationBarItem(
      icon: Icon(Icons.home_outlined),
      activeIcon: Icon(Icons.home),
      label: 'Home',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.apartment_outlined),
      activeIcon: Icon(Icons.apartment),
      label: 'Properties',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.receipt_long_outlined),
      activeIcon: Icon(Icons.receipt_long),
      label: 'Payments',
    ),
    BottomNavigationBarItem(
      icon: Icon(Icons.more_horiz_outlined),
      activeIcon: Icon(Icons.more_horiz),
      label: 'More',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _tabs,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Colors.grey.shade200)),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (i) => setState(() => _currentIndex = i),
          type: BottomNavigationBarType.fixed,
          selectedItemColor: kPrimary,
          unselectedItemColor: Colors.grey.shade500,
          backgroundColor: Colors.white,
          selectedLabelStyle: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w600,
            fontSize: 11,
          ),
          unselectedLabelStyle: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w400,
            fontSize: 11,
          ),
          elevation: 0,
          items: _navItems,
        ),
      ),
    );
  }
}
