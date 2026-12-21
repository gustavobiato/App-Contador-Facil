import 'package:contador_facil/data/play_purchase_service.dart';
import 'package:contador_facil/data/purchase_service.dart';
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
}
