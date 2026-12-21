import 'package:contador_facil/data/play_purchase_service.dart';
import 'package:contador_facil/data/purchase_service.dart';
import 'package:contador_facil/domain/purchase_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

void main() {
  test('cada estado da loja vira o resultado certo para o app', () {
    expect(outcomeForStatus(PurchaseStatus.purchased), PurchaseOutcome.purchased);
    expect(outcomeForStatus(PurchaseStatus.restored), PurchaseOutcome.restored);
    expect(outcomeForStatus(PurchaseStatus.canceled), PurchaseOutcome.cancelled);
    expect(outcomeForStatus(PurchaseStatus.error), PurchaseOutcome.error);
  });

  test('pagamento pendente não concede nem recusa', () {
    expect(outcomeForStatus(PurchaseStatus.pending), isNull);
  });

  test('todo estado da loja está coberto', () {
    for (final s in PurchaseStatus.values) {
      if (s == PurchaseStatus.pending) continue;
      expect(outcomeForStatus(s), isNotNull, reason: '$s sem tratamento');
    }
  });

  _checkTests();
}

typedef _P = ({String productId, PurchaseStatus status});

void _checkTests() {
  group('conferência do Pro na loja (reembolso)', () {
    _P p(String id, PurchaseStatus s) => (productId: id, status: s);

    test('compra do Pro na lista: continua valendo', () {
      expect(
        checkFromPastPurchases(
          hadError: false,
          purchases: [p(proProductId, PurchaseStatus.purchased)],
        ),
        PurchaseCheck.stillOwned,
      );
    });

    test('lista sem o Pro (e sem erro): não é dono', () {
      expect(
        checkFromPastPurchases(hadError: false, purchases: const []),
        PurchaseCheck.notOwned,
      );
      expect(
        checkFromPastPurchases(
          hadError: false,
          purchases: [p('outro_produto', PurchaseStatus.purchased)],
        ),
        PurchaseCheck.notOwned,
      );
    });

    test('erro da loja nunca conta como "sem compra"', () {
      expect(
        checkFromPastPurchases(hadError: true, purchases: const []),
        PurchaseCheck.unknown,
      );
    });

    test('pagamento pendente não decide', () {
      expect(
        checkFromPastPurchases(
          hadError: false,
          purchases: [p(proProductId, PurchaseStatus.pending)],
        ),
        PurchaseCheck.unknown,
      );
    });
  });
}
