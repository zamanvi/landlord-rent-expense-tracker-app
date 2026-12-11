import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../main.dart';
import '../services/storage_service.dart';
import 'reports_screen.dart';
import 'backup_screen.dart';
import 'paywall_screen.dart';
import 'settings_screen.dart';
import 'home_screen.dart';
import 'templates_screen.dart';
import 'branding_settings_screen.dart';
import 'automation_screen.dart';
import 'rent_roll_screen.dart';
import 'csv_export_sheet.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  static const _privacyUrl =
      'https://zamanvi.github.io/landlord-rent-expense-tracker/privacy-policy.html';
  static const _termsUrl =
      'https://zamanvi.github.io/landlord-rent-expense-tracker/terms.html';
  static const _manageSubscriptionUrl =
      'https://play.google.com/store/account/subscriptions';
  static const _supportEmail = 'norozzaman996@gmail.com';

  Future<void> _openUrl(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the link.')),
      );
    }
  }

  Future<void> _openPaywall() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PaywallScreen()),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Pro Banner ────────────────────────
          ValueListenableBuilder(
            valueListenable: StorageService.appSettingsListenable,
            builder: (ctx, _, __) => StorageService.isPro
                ? const SizedBox.shrink()
                : _buildProBanner(ctx),
          ),
          const SizedBox(height: 8),

          // ── Reports ──────────────────────────
          _sectionHeader('Money & Reports'),
          _menuItem(
            context,
            icon: Icons.table_chart_outlined,
            iconColor: const Color(0xFF0F766E),
            title: 'Rent Roll',
            subtitle: 'Rent due versus collected, month by month',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const RentRollScreen()),
            ),
          ),
          _menuItem(
            context,
            icon: Icons.bar_chart_rounded,
            iconColor: const Color(0xFF0F766E),
            title: 'Tax Summary & PDF Reports', pro: true,
            subtitle: 'Annual tax summary, rent receipts & PDF reports',
            onTap: () {
              if (!StorageService.isPro) {
                _openPaywall();
              } else {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ReportsScreen()),
                );
              }
            },
          ),

          _menuItem(
            context,
            icon: Icons.download_outlined,
            iconColor: const Color(0xFF0F766E),
            title: 'Export CSV', pro: true,
            subtitle: 'Payments and expenses for your accountant',
            onTap: () {
              if (!StorageService.isPro) {
                _openPaywall();
              } else {
                showCsvExportSheet(context);
              }
            },
          ),

          const SizedBox(height: 8),
          // ── Inspections ───────────────────────
          _sectionHeader('Inspections'),
          _menuItem(
            context,
            icon: Icons.checklist_rounded,
            iconColor: kPrimary,
            title: 'All Inspections',
            subtitle: 'View & manage inspection reports',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const _AllInspectionsScreen()),
            ),
          ),
          _menuItem(
            context,
            icon: Icons.list_alt_rounded,
            iconColor: kPrimary,
            title: 'Checklist Templates',
            subtitle: 'Create & edit inspection checklists',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TemplatesScreen()),
            ),
          ),

          const SizedBox(height: 8),
          // ── Settings ─────────────────────────
          _sectionHeader('Settings'),
          _menuItem(
            context,
            icon: Icons.tune_rounded,
            iconColor: const Color(0xFF2563EB),
            title: 'Automation',
            subtitle: 'Auto rent, late fees, weekly backup',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AutomationScreen()),
            ),
          ),
          _menuItem(
            context,
            icon: Icons.tune_outlined,
            iconColor: const Color(0xFF0F766E),
            title: 'App Settings',
            subtitle: 'Theme, appearance & preferences',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
          _menuItem(
            context,
            icon: Icons.cloud_sync_outlined,
            iconColor: const Color(0xFF2563EB),
            title: 'Backup & Restore',
            subtitle: 'Google Drive backup, local export & restore',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const BackupScreen()),
            ),
          ),
          _menuItem(
            context,
            icon: Icons.business_outlined,
            iconColor: const Color(0xFF7C3AED),
            title: 'Company Branding', pro: true,
            subtitle: 'Logo, contact info & PDF terms',
            onTap: () {
              if (!StorageService.isPro) {
                _openPaywall();
              } else {
                Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const BrandingSettingsScreen()),
                );
              }
            },
          ),

          const SizedBox(height: 8),
          // ── About ─────────────────────────────
          _sectionHeader('Help & About'),
          _menuItem(
            context,
            icon: Icons.info_outline_rounded,
            iconColor: Colors.grey.shade600,
            title: 'App Version',
            subtitle: 'v4.1.0 — Landlord Rent Expense Tracker',
            onTap: null,
          ),
          _menuItem(
            context,
            icon: Icons.privacy_tip_outlined,
            iconColor: Colors.grey.shade600,
            title: 'Privacy Policy',
            subtitle: 'How we handle your data',
            onTap: () => _openUrl(Uri.parse(_privacyUrl)),
          ),
          _menuItem(
            context,
            icon: Icons.gavel_outlined,
            iconColor: Colors.grey.shade600,
            title: 'Terms of Service',
            subtitle: 'Terms & conditions',
            onTap: () => _openUrl(Uri.parse(_termsUrl)),
          ),
          _menuItem(
            context,
            icon: Icons.mail_outline_rounded,
            iconColor: Colors.grey.shade600,
            title: 'Contact Support',
            subtitle: _supportEmail,
            onTap: () => _openUrl(Uri(
              scheme: 'mailto',
              path: _supportEmail,
              queryParameters: {'subject': 'Landlord Rent Expense Tracker support'},
            )),
          ),
          _menuItem(
            context,
            icon: Icons.credit_card_outlined,
            iconColor: Colors.grey.shade600,
            title: 'Manage Subscription',
            subtitle: 'Change or cancel in Google Play',
            onTap: () => _openUrl(Uri.parse(_manageSubscriptionUrl)),
          ),
        ],
      ),
    );
  }

  Widget _buildProBanner(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [kPrimary, Color(0xFF0D9488)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Upgrade to Pro',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Unlimited properties, full history\n& IRS Schedule E export',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: Colors.white70,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kAmber,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              textStyle: const TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  fontSize: 13),
            ),
            onPressed: _openPaywall,
            child: const Text('See Plans'),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 6),
        child: Text(
          title.toUpperCase(),
          style: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w700,
            fontSize: 11,
            letterSpacing: 0.8,
            color: Color(0xFF9CA3AF),
          ),
        ),
      );

  Widget _menuItem(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
    bool pro = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: ListTile(
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: iconColor.withAlpha(20),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: Color(0xFF111827)),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              color: Color(0xFF6B7280)),
        ),
        trailing: onTap == null
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (pro && !StorageService.isPro)
                    Container(
                      margin: const EdgeInsets.only(right: 4),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: kAmber.withAlpha(30),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text('PRO',
                          style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: kAmber)),
                    ),
                  const Icon(Icons.chevron_right, color: Color(0xFF9CA3AF)),
                ],
              ),
        onTap: onTap,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// All Inspections (পুরানো home screen-এর inspection list)
// ─────────────────────────────────────────────
class _AllInspectionsScreen extends StatefulWidget {
  const _AllInspectionsScreen();

  @override
  State<_AllInspectionsScreen> createState() => _AllInspectionsScreenState();
}

class _AllInspectionsScreenState extends State<_AllInspectionsScreen>
    with RouteAware {
  List<dynamic> _inspections = [];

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
      setState(() => _inspections = StorageService.getInspections());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('All Inspections')),
      body: _inspections.isEmpty
          ? const Center(
              child: Text(
                'No inspections yet.\nStart one from a Property.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: Color(0xFF9CA3AF),
                    height: 1.6),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _inspections.length,
              itemBuilder: (_, i) {
                final ins = _inspections[i] as dynamic;
                return Dismissible(
                  key: Key(ins.id),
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
                  onDismissed: (_) async {
                    await StorageService.deleteInspection(ins.id);
                    _refresh();
                  },
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.checklist_rounded,
                          color: kPrimary),
                      title: Text(
                        ins.propertyAddress,
                        style: const TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                            fontSize: 14),
                      ),
                      subtitle: Text(
                        '${ins.templateName} · ${ins.date.year}-${ins.date.month.toString().padLeft(2, '0')}-${ins.date.day.toString().padLeft(2, '0')}',
                        style: const TextStyle(
                            fontFamily: 'Inter', fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right,
                          color: Color(0xFF9CA3AF)),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
