import 'dart:async';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'storage_service.dart';

// ─────────────────────────────────────────────────────────────
// Product IDs — must match Google Play Console exactly
// ─────────────────────────────────────────────────────────────
class ProSku {
  static const monthly  = 'landlord_pro_monthly';   // $5.99/mo
  static const yearly   = 'landlord_pro_yearly';    // $39.99/yr
  static const lifetime = 'landlord_pro_lifetime';  // $79.99 one-time
}

class PurchaseService {
  static final InAppPurchase _iap = InAppPurchase.instance;
  static StreamSubscription<List<PurchaseDetails>>? _sub;

  static final _purchaseController =
      StreamController<PurchaseResult>.broadcast();

  /// Listen to purchase results in UI
  static Stream<PurchaseResult> get purchaseStream =>
      _purchaseController.stream;

  static List<ProductDetails> _products = [];
  static List<ProductDetails> get products => _products;

  static bool _available = false;
  static bool get isAvailable => _available;

  // Set when Google Play confirms an active purchase during this app run.
  static bool _confirmedThisRun = false;

  // Subscriptions are re-confirmed with Google Play on every launch. If Play
  // cannot be reached we keep Pro for this many days before asking again.
  static const _subscriptionGraceDays = 7;

  // ─────────────────────────────────────────────────────────────
  // INITIALIZE — call once at app start
  // ─────────────────────────────────────────────────────────────
  static Future<void> initialize() async {
    _available = await _iap.isAvailable();
    if (!_available) {
      debugPrint('In-App Purchase not available on this device');
      return;
    }

    // Listen to purchase updates
    _sub = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onError: (e) => debugPrint('IAP stream error: $e'),
    );

    await loadProducts();
    await _restorePurchases();
    // Do not block app start while waiting for Play.
    unawaited(validateEntitlement());
  }

  // ─────────────────────────────────────────────────────────────
  // VALIDATE ENTITLEMENT (no server)
  // Play Billing returns only active purchases on restore. Each confirmed
  // purchase renews the local expiry. If the local expiry has passed and Play
  // did not confirm anything, Pro is turned off (cancelled or expired).
  // Lifetime is never revoked here.
  // ─────────────────────────────────────────────────────────────
  static Future<void> validateEntitlement() async {
    final s = StorageService.getAppSettings();
    if (!s.isPro) return;
    if (s.proExpiryDate == 'lifetime' || s.proExpiryDate.isEmpty) return;

    final expiry = DateTime.tryParse(s.proExpiryDate);
    if (expiry == null || expiry.isAfter(DateTime.now())) return;
    if (!_available) return; // offline or no Play: try again next launch

    await Future.delayed(const Duration(seconds: 8));
    if (_confirmedThisRun) return;

    final latest = StorageService.getAppSettings();
    if (latest.proExpiryDate == 'lifetime') return;
    latest.isPro = false;
    latest.proExpiryDate = '';
    await StorageService.saveAppSettings(latest);
    debugPrint('Pro turned off: no active purchase found on Google Play');
  }

  // ─────────────────────────────────────────────────────────────
  // LOAD PRODUCTS from Google Play
  // ─────────────────────────────────────────────────────────────
  static Future<void> loadProducts() async {
    if (!_available) return;

    const ids = {
      ProSku.monthly,
      ProSku.yearly,
      ProSku.lifetime,
    };

    final response = await _iap.queryProductDetails(ids);
    if (response.error != null) {
      debugPrint('Product query error: ${response.error}');
      return;
    }

    _products = response.productDetails;

    // Sort: monthly → yearly → lifetime
    _products.sort((a, b) {
      const order = [ProSku.monthly, ProSku.yearly, ProSku.lifetime];
      return order.indexOf(a.id).compareTo(order.indexOf(b.id));
    });

    debugPrint('Loaded ${_products.length} products');
  }

  // ─────────────────────────────────────────────────────────────
  // BUY
  // ─────────────────────────────────────────────────────────────
  static Future<bool> buyProduct(ProductDetails product) async {
    if (!_available) return false;

    final param = PurchaseParam(productDetails: product);

    // Lifetime = consumable purchase type for one-time unlock
    // Monthly/Yearly = subscriptions
    if (product.id == ProSku.lifetime) {
      return _iap.buyNonConsumable(purchaseParam: param);
    } else {
      return _iap.buyNonConsumable(purchaseParam: param);
    }
  }

  // ─────────────────────────────────────────────────────────────
  // RESTORE past purchases (e.g. reinstall)
  // ─────────────────────────────────────────────────────────────
  static Future<void> _restorePurchases() async {
    await _iap.restorePurchases();
  }

  static Future<void> restorePurchases() => _restorePurchases();

  // ─────────────────────────────────────────────────────────────
  // HANDLE incoming purchase events
  // ─────────────────────────────────────────────────────────────
  static Future<void> _onPurchaseUpdate(
      List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      switch (purchase.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _handleSuccessfulPurchase(purchase);
          break;
        case PurchaseStatus.error:
          _purchaseController.add(PurchaseResult.error(
              purchase.error?.message ?? 'Purchase failed'));
          break;
        case PurchaseStatus.canceled:
          _purchaseController.add(PurchaseResult.cancelled());
          break;
        case PurchaseStatus.pending:
          _purchaseController.add(PurchaseResult.pending());
          break;
      }

      // Complete purchase to remove from queue
      if (purchase.pendingCompletePurchase) {
        await _iap.completePurchase(purchase);
      }
    }
  }

  static Future<void> _handleSuccessfulPurchase(
      PurchaseDetails purchase) async {
    _confirmedThisRun = true;
    final settings = StorageService.getAppSettings();
    settings.isPro = true;

    if (purchase.productID == ProSku.lifetime) {
      settings.proExpiryDate = 'lifetime';
    } else if (settings.proExpiryDate != 'lifetime') {
      // Monthly or yearly: short renewable window, renewed every time Play
      // confirms the subscription is still active.
      final expiry =
          DateTime.now().add(const Duration(days: _subscriptionGraceDays));
      settings.proExpiryDate = expiry.toIso8601String();
    }

    await StorageService.saveAppSettings(settings);
    _purchaseController.add(PurchaseResult.success(purchase.productID));
  }

  // ─────────────────────────────────────────────────────────────
  // Cleanup
  // ─────────────────────────────────────────────────────────────
  static void dispose() {
    _sub?.cancel();
    _purchaseController.close();
  }

  // ─────────────────────────────────────────────────────────────
  // Helper: get product by SKU
  // ─────────────────────────────────────────────────────────────
  static ProductDetails? getProduct(String sku) {
    try {
      return _products.firstWhere((p) => p.id == sku);
    } catch (_) {
      return null;
    }
  }

  // Fallback prices when Play Store not available (dev mode)
  static String fallbackPrice(String sku) {
    switch (sku) {
      case ProSku.monthly:  return r'$5.99/mo';
      case ProSku.yearly:   return r'$39.99/yr';
      case ProSku.lifetime: return r'$79.99';
      default: return '';
    }
  }
}

// ─────────────────────────────────────────────────────────────
// Purchase Result
// ─────────────────────────────────────────────────────────────
enum PurchaseStatus2 { success, error, cancelled, pending }

class PurchaseResult {
  final PurchaseStatus2 status;
  final String? productId;
  final String? errorMessage;

  PurchaseResult._({
    required this.status,
    this.productId,
    this.errorMessage,
  });

  factory PurchaseResult.success(String productId) =>
      PurchaseResult._(status: PurchaseStatus2.success, productId: productId);
  factory PurchaseResult.error(String msg) =>
      PurchaseResult._(status: PurchaseStatus2.error, errorMessage: msg);
  factory PurchaseResult.cancelled() =>
      PurchaseResult._(status: PurchaseStatus2.cancelled);
  factory PurchaseResult.pending() =>
      PurchaseResult._(status: PurchaseStatus2.pending);
}
