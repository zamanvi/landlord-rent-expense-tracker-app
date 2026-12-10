import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../services/purchase_service.dart';
import '../services/storage_service.dart';

class PaywallScreen extends StatefulWidget {
  final bool isDismissible;
  const PaywallScreen({super.key, this.isDismissible = true});

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  static const _teal  = Color(0xFF0F766E);
  static const _amber = Color(0xFFF59E0B);
  static const _dark  = Color(0xFF111827);

  String _selectedSku = ProSku.yearly; // default
  bool _loading = false;
  bool _loadingProducts = true;
  String? _errorMsg;

  StreamSubscription<PurchaseResult>? _sub;

  @override
  void initState() {
    super.initState();
    _loadProducts();
    _sub = PurchaseService.purchaseStream.listen(_onPurchaseResult);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    await PurchaseService.loadProducts();
    if (mounted) setState(() => _loadingProducts = false);
  }

  void _onPurchaseResult(PurchaseResult result) {
    if (!mounted) return;
    setState(() => _loading = false);

    switch (result.status) {
      case PurchaseStatus2.success:
        _showSuccess();
        break;
      case PurchaseStatus2.error:
        setState(() => _errorMsg = result.errorMessage);
        break;
      case PurchaseStatus2.cancelled:
        // No message needed
        break;
      case PurchaseStatus2.pending:
        setState(() => _loading = true);
        break;
    }
  }

  void _showSuccess() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: _teal, size: 56),
            const SizedBox(height: 12),
            const Text('Welcome to Pro! 🎉',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 8),
            const Text(
              'You now have unlimited properties, full history, '
              'and all Pro features.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context); // close dialog
              Navigator.pop(context); // close paywall
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _teal,
              foregroundColor: Colors.white,
            ),
            child: const Text('Get Started'),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _dark,
      appBar: widget.isDismissible
          ? AppBar(
              backgroundColor: _dark,
              foregroundColor: Colors.white,
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            )
          : null,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const SizedBox(height: 20),
                // Crown icon + headline
                _buildHero(),
                const SizedBox(height: 28),
                // Feature list
                _buildFeatureList(),
                const SizedBox(height: 28),
                // Plan selector
                _buildPlanSelector(),
                const SizedBox(height: 20),
                // Error
                if (_errorMsg != null)
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.shade900,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(_errorMsg!,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 12)),
                  ),
                const SizedBox(height: 16),
                // CTA button
                _buildCtaButton(),
                const SizedBox(height: 14),
                // Restore + legal
                _buildFooter(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  Widget _buildHero() => Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: _amber.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.workspace_premium,
                color: _amber, size: 38),
          ),
          const SizedBox(height: 16),
          const Text(
            'Upgrade to Pro',
            style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5),
          ),
          const SizedBox(height: 8),
          Text(
            'Everything you need to manage your rental portfolio',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Colors.grey.shade400,
                fontSize: 14,
                height: 1.4),
          ),
        ],
      );

  // ─────────────────────────────────────────────────────────────
  Widget _buildFeatureList() {
    final features = [
      ('Unlimited properties', Icons.home_work_outlined),
      ('Full payment history — no limits', Icons.history),
      ('IRS Schedule E PDF export', Icons.picture_as_pdf_outlined),
      ('Push notifications for overdue rent', Icons.notifications_outlined),
      ('Google Drive backup, weekly automatic', Icons.cloud_outlined),
      ('Security deposit ledger', Icons.account_balance_wallet_outlined),
      ('Late fee rules and lease renewal reminders', Icons.event_repeat_outlined),
      ('CSV export for your accountant', Icons.table_view_outlined),
      ('Expense receipt photo storage', Icons.receipt_long_outlined),
      ('Company branding on all PDFs', Icons.branding_watermark_outlined),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        children: features
            .map((f) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: _teal.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(f.$2, color: _teal, size: 15),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(f.$1,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w500)),
                      ),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  Widget _buildPlanSelector() {
    final plans = [
      _PlanOption(
          sku: ProSku.monthly,
          label: 'Monthly',
          price: _price(ProSku.monthly),
          sub: 'Billed monthly',
          badge: null),
      _PlanOption(
          sku: ProSku.yearly,
          label: 'Yearly',
          price: _price(ProSku.yearly),
          sub: 'Save ~44% vs monthly',
          badge: 'BEST VALUE'),
      _PlanOption(
          sku: ProSku.lifetime,
          label: 'Lifetime',
          price: _price(ProSku.lifetime),
          sub: 'Pay once, own forever',
          badge: null),
    ];

    return Column(
      children: plans.map((p) => _planTile(p)).toList(),
    );
  }

  Widget _planTile(_PlanOption plan) {
    final isSelected = _selectedSku == plan.sku;
    return GestureDetector(
      onTap: () => setState(() => _selectedSku = plan.sku),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? _teal.withOpacity(0.18)
              : Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? _teal : Colors.white.withOpacity(0.1),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            // Radio
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: isSelected ? _teal : Colors.grey.shade600,
                    width: 2),
                color: isSelected ? _teal : Colors.transparent,
              ),
              child: isSelected
                  ? const Icon(Icons.check, size: 12, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 14),
            // Label + sub
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(plan.label,
                          style: TextStyle(
                              color: isSelected ? Colors.white : Colors.grey.shade300,
                              fontWeight: FontWeight.w600,
                              fontSize: 15)),
                      if (plan.badge != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _amber,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(plan.badge!,
                              style: const TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black)),
                        ),
                      ],
                    ],
                  ),
                  Text(plan.sub,
                      style: TextStyle(
                          color: Colors.grey.shade500, fontSize: 11)),
                ],
              ),
            ),
            // Price
            Text(
              plan.price,
              style: TextStyle(
                  color: isSelected ? _teal : Colors.grey.shade300,
                  fontWeight: FontWeight.w700,
                  fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  Widget _buildCtaButton() {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed: _loading ? null : _purchase,
        style: ElevatedButton.styleFrom(
          backgroundColor: _teal,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14)),
          elevation: 0,
        ),
        child: _loading
            ? const CircularProgressIndicator(
                color: Colors.white, strokeWidth: 2)
            : Text(
                'Subscribe — ${_price(_selectedSku)}',
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700),
              ),
      ),
    );
  }

  Widget _buildFooter() => Column(
        children: [
          TextButton(
            onPressed: _restore,
            child: Text('Restore Purchases',
                style: TextStyle(
                    color: Colors.grey.shade500, fontSize: 12)),
          ),
          Text(
            'Subscriptions auto-renew unless cancelled 24h before renewal. '
            'Manage in Google Play.',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Colors.grey.shade600, fontSize: 10, height: 1.4),
          ),
        ],
      );

  // ─────────────────────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────────────────────
  String _price(String sku) {
    final p = PurchaseService.getProduct(sku);
    return p?.price ?? PurchaseService.fallbackPrice(sku);
  }

  Future<void> _purchase() async {
    setState(() {
      _loading = true;
      _errorMsg = null;
    });

    final product = PurchaseService.getProduct(_selectedSku);
    if (product == null) {
      if (kDebugMode) {
        // Debug build only (emulator / no Play Store): unlock directly for testing.
        final settings = StorageService.getAppSettings();
        settings.isPro = true;
        settings.proExpiryDate =
            _selectedSku == ProSku.lifetime ? 'lifetime' : '';
        await StorageService.saveAppSettings(settings);
        setState(() => _loading = false);
        _showSuccess();
        return;
      }
      // Release build: never grant Pro without a real store purchase.
      setState(() {
        _loading = false;
        _errorMsg = 'Store is unavailable right now. Please try again later.';
      });
      return;
    }

    await PurchaseService.buyProduct(product);
  }

  Future<void> _restore() async {
    setState(() => _loading = true);
    await PurchaseService.restorePurchases();
    if (mounted) setState(() => _loading = false);
  }
}

class _PlanOption {
  final String sku;
  final String label;
  final String price;
  final String sub;
  final String? badge;
  const _PlanOption({
    required this.sku,
    required this.label,
    required this.price,
    required this.sub,
    required this.badge,
  });
}
