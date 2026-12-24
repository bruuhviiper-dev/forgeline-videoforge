import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'entitlement.dart';

class PurchaseService extends ChangeNotifier {
  static const List<String> subscriptionIds = [
    'videoforge_weekly',
    'videoforge_monthly',
    'videoforge_annual',
  ];
  static const String productPro = 'videoforge_annual';
  static const String productLifetime = 'videoforge_pro_lifetime';

  Entitlement _entitlement = const Entitlement.free();
  Entitlement get entitlement => _entitlement;
  bool get isPro => _entitlement.isPro;

  List<ProductDetails> _products = [];
  List<ProductDetails> get products => _products;

  StreamSubscription<List<PurchaseDetails>>? _sub;

  Future<void> init() async {
    _entitlement = await Entitlement.fromCache();
    notifyListeners();

    _sub = InAppPurchase.instance.purchaseStream.listen(_onPurchaseUpdate);
    await _loadProducts();
    await InAppPurchase.instance.restorePurchases();
  }

  Future<void> _loadProducts() async {
    final ids = {...subscriptionIds, productLifetime};
    final res = await InAppPurchase.instance.queryProductDetails(ids);
    _products = res.productDetails;
    if (kDebugMode && res.notFoundIDs.isNotEmpty) {
      print('[PurchaseService] not found: ${r'$'}{res.notFoundIDs}');
    }
  }

  void _onPurchaseUpdate(List<PurchaseDetails> purchases) {
    for (final p in purchases) {
      if (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored) {
        _grantPro(p.productID);
        if (p.pendingCompletePurchase) InAppPurchase.instance.completePurchase(p);
      } else if (p.status == PurchaseStatus.error) {
        if (kDebugMode) print('[PurchaseService] error: ${r'$'}{p.error}');
      }
    }
  }

  void _grantPro(String productId) {
    final src = productId == productLifetime
        ? EntitlementSource.lifetime
        : EntitlementSource.subscription;
    _entitlement = Entitlement.pro(source: src);
    _entitlement.persist();
    notifyListeners();
  }

  Future<void> purchase(ProductDetails product) async {
    final param = PurchaseParam(productDetails: product);
    if (product.id == productLifetime) {
      await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
    } else {
      await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
    }
  }

  Future<void> restore() => InAppPurchase.instance.restorePurchases();

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}