import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../domain/purchase_state.dart';
import 'purchase_service.dart';

/// Como o app reage a cada estado de compra informado pela loja.
/// `null` = ainda sem resposta final (pagamento pendente).
PurchaseOutcome? outcomeForStatus(PurchaseStatus status) => switch (status) {
      PurchaseStatus.purchased => PurchaseOutcome.purchased,
      PurchaseStatus.restored => PurchaseOutcome.restored,
      PurchaseStatus.canceled => PurchaseOutcome.cancelled,
      PurchaseStatus.error => PurchaseOutcome.error,
      PurchaseStatus.pending => null,
    };

/// Decide, a partir da lista que a loja devolveu, se o Pro ainda vale.
/// Erro ou pagamento pendente nunca contam como "sem compra".
PurchaseCheck checkFromPastPurchases({
  required bool hadError,
  required Iterable<({String productId, PurchaseStatus status})> purchases,
}) {
  if (hadError) return PurchaseCheck.unknown;
  final mine = purchases.where((p) => p.productId == proProductId).toList();
  if (mine.isEmpty) return PurchaseCheck.notOwned;
  if (mine.any((p) => p.status == PurchaseStatus.purchased ||
      p.status == PurchaseStatus.restored)) {
    return PurchaseCheck.stillOwned;
  }
  return PurchaseCheck.unknown;
}

/// Compra única do Pro pelo Google Play Billing (seção 9 da proposta).
///
/// Sem backend: a confirmação da loja é aceita no aparelho e gravada
/// localmente (D-16). A fonte da verdade continua sendo "Restaurar compra".
class PlayPurchaseService implements PurchaseService {
  PlayPurchaseService({InAppPurchase? iap, this.restoreWait = const Duration(seconds: 8)})
      : _iap = iap ?? InAppPurchase.instance {
    _sub = _iap.purchaseStream.listen(_onUpdates, onError: (_) {});
  }

  final InAppPurchase _iap;
  final Duration restoreWait;
  late final StreamSubscription<List<PurchaseDetails>> _sub;

  final _late = StreamController<PurchaseOutcome>.broadcast();
  Completer<PurchaseOutcome>? _waiting;

  @override
  String get source => 'play';

  @override
  Stream<PurchaseOutcome> get lateGrants => _late.stream;

  Future<void> dispose() async {
    await _sub.cancel();
    await _late.close();
  }

  Future<ProductDetails?> _details() async {
    if (!await _iap.isAvailable()) return null;
    final response = await _iap.queryProductDetails({proProductId});
    if (response.error != null || response.productDetails.isEmpty) return null;
    return response.productDetails.first;
  }

  @override
  Future<ProductInfo?> loadProduct() async {
    try {
      final d = await _details();
      return d == null ? null : ProductInfo(id: d.id, price: d.price);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PurchaseOutcome> buyPro() async {
    if (_waiting != null) return PurchaseOutcome.error;
    try {
      final d = await _details();
      if (d == null) return PurchaseOutcome.unavailable;
      final waiting = _waiting = Completer<PurchaseOutcome>();
      final started =
          await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: d));
      if (!started) {
        _waiting = null;
        return PurchaseOutcome.error;
      }
      // O diálogo do Google pode demorar (cartão, biometria): espera até 5 min.
      return await waiting.future.timeout(
        const Duration(minutes: 5),
        onTimeout: () => PurchaseOutcome.error,
      );
    } catch (_) {
      return PurchaseOutcome.error;
    } finally {
      _waiting = null;
    }
  }

  @override
  Future<PurchaseOutcome> restore() async {
    if (_waiting != null) return PurchaseOutcome.error;
    try {
      if (!await _iap.isAvailable()) return PurchaseOutcome.unavailable;
      final waiting = _waiting = Completer<PurchaseOutcome>();
      await _iap.restorePurchases();
      // Sem compra, a loja simplesmente não manda nada: o tempo esgotado
      // significa "nada para restaurar".
      return await waiting.future.timeout(
        restoreWait,
        onTimeout: () => PurchaseOutcome.nothingToRestore,
      );
    } catch (_) {
      return PurchaseOutcome.error;
    } finally {
      _waiting = null;
    }
  }

  @override
  Future<PurchaseCheck> checkPro() async {
    try {
      if (!await _iap.isAvailable()) return PurchaseCheck.unknown;
      final android =
          _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
      final r = await android.queryPastPurchases();
      return checkFromPastPurchases(
        hadError: r.error != null,
        purchases: [
          for (final p in r.pastPurchases)
            (productId: p.productID, status: p.status),
        ],
      );
    } catch (_) {
      return PurchaseCheck.unknown;
    }
  }

  Future<void> _onUpdates(List<PurchaseDetails> updates) async {
    for (final p in updates) {
      if (p.productID != proProductId) continue;

      final outcome = outcomeForStatus(p.status);
      if (outcome == null) continue; // pendente: espera a confirmação

      if (p.pendingCompletePurchase) {
        try {
          await _iap.completePurchase(p);
        } catch (_) {
          // Sem reconhecer a compra o Google a estorna em alguns dias; a
          // próxima abertura do app recebe o evento de novo e tenta outra vez.
        }
      }

      final waiting = _waiting;
      if (waiting != null && !waiting.isCompleted) {
        waiting.complete(outcome);
      } else if (outcome == PurchaseOutcome.purchased ||
          outcome == PurchaseOutcome.restored) {
        _late.add(outcome);
      }
    }
  }
}
