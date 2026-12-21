import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/purchase_state.dart';

class ProductInfo {
  const ProductInfo({required this.id, required this.price});
  final String id;

  /// Preço já formatado pela loja, na moeda do usuário (ex.: `R$ 9,90`).
  final String price;
}

enum PurchaseOutcome {
  purchased,
  restored,
  nothingToRestore,
  cancelled,
  unavailable,
  error,
}

/// Fronteira com a loja. A implementação real é `PlayPurchaseService`
/// (`in_app_purchase`, Google Play Billing); o resto do app só conhece isto.
abstract interface class PurchaseService {
  /// `null` quando a loja não responde (offline, produto inexistente).
  Future<ProductInfo?> loadProduct();
  Future<PurchaseOutcome> buyPro();
  Future<PurchaseOutcome> restore();

  /// Pergunta à loja, sem mexer em nada, se a compra do Pro ainda existe
  /// (detecta reembolso). Na dúvida devolve [PurchaseCheck.unknown].
  Future<PurchaseCheck> checkPro();

  /// De onde vem a confirmação gravada em [PurchaseState.source].
  String get source;

  /// Compras confirmadas fora de um pedido do usuário (ex.: pagamento que
  /// estava pendente e foi aprovado depois). O app grava o Pro ao recebê-las.
  Stream<PurchaseOutcome> get lateGrants;
}

/// Padrão enquanto o Billing real não existe: nada é vendido nem concedido.
class StubPurchaseService implements PurchaseService {
  const StubPurchaseService();

  @override
  String get source => 'stub';

  @override
  Stream<PurchaseOutcome> get lateGrants => const Stream.empty();

  @override
  Future<ProductInfo?> loadProduct() async => null;

  @override
  Future<PurchaseOutcome> buyPro() async => PurchaseOutcome.unavailable;

  @override
  Future<PurchaseOutcome> restore() async => PurchaseOutcome.unavailable;

  @override
  Future<PurchaseCheck> checkPro() async => PurchaseCheck.unknown;
}

/// Só em builds de depuração: concede o Pro na hora, para testar limites e
/// telas. Em release, `kDebugMode` é falso e o provedor usa o stub.
class DebugPurchaseService implements PurchaseService {
  const DebugPurchaseService();

  @override
  String get source => 'debug';

  @override
  Stream<PurchaseOutcome> get lateGrants => const Stream.empty();

  @override
  Future<ProductInfo?> loadProduct() async =>
      const ProductInfo(id: proProductId, price: 'R\$ 9,90');

  @override
  Future<PurchaseOutcome> buyPro() async {
    assert(kDebugMode);
    return PurchaseOutcome.purchased;
  }

  @override
  Future<PurchaseOutcome> restore() async {
    assert(kDebugMode);
    return PurchaseOutcome.restored;
  }

  @override
  Future<PurchaseCheck> checkPro() async => PurchaseCheck.unknown;
}
