import 'package:contador_facil/domain/purchase_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reembolso do Pro: o app confere a loja e só revoga com certeza razoável.
void main() {
  final now = DateTime(2026, 12, 21, 8);
  final pro = PurchaseState.pro(source: 'play', at: DateTime(2026, 12, 1));

  test('loja confirma: continua Pro, zera as dúvidas e atualiza a data', () {
    final doubtful = PurchaseState(
      status: ProStatus.pro,
      source: 'play',
      verifiedAt: DateTime(2026, 12, 1),
      misses: 1,
    );
    final next = applyProCheck(doubtful, PurchaseCheck.stillOwned, now: now);
    expect(next.isPro, isTrue);
    expect(next.misses, 0);
    expect(next.verifiedAt, now);
    expect(next.source, 'play');
  });

  test('sem resposta confiável nunca muda nada', () {
    expect(applyProCheck(pro, PurchaseCheck.unknown, now: now), same(pro));
  });

  test('uma ausência só anota a dúvida', () {
    final next = applyProCheck(pro, PurchaseCheck.notOwned, now: now);
    expect(next.isPro, isTrue);
    expect(next.misses, 1);
    expect(next.verifiedAt, pro.verifiedAt, reason: 'não finge que confirmou');
  });

  test('duas ausências seguidas revogam o Pro', () {
    var s = applyProCheck(pro, PurchaseCheck.notOwned, now: now);
    s = applyProCheck(s, PurchaseCheck.notOwned, now: now);
    expect(s.isPro, isFalse);
    expect(s.source, isNull);
    expect(s.misses, 0);
  });

  test('uma confirmação no meio zera a contagem', () {
    var s = applyProCheck(pro, PurchaseCheck.notOwned, now: now);
    s = applyProCheck(s, PurchaseCheck.stillOwned, now: now);
    s = applyProCheck(s, PurchaseCheck.notOwned, now: now);
    expect(s.isPro, isTrue);
    expect(s.misses, 1);
  });

  test('"sem resposta" entre duas ausências não conta nem zera', () {
    var s = applyProCheck(pro, PurchaseCheck.notOwned, now: now);
    s = applyProCheck(s, PurchaseCheck.unknown, now: now);
    expect(s.misses, 1);
    s = applyProCheck(s, PurchaseCheck.notOwned, now: now);
    expect(s.isPro, isFalse);
  });

  test('plano grátis fica como está', () {
    const free = PurchaseState();
    expect(applyProCheck(free, PurchaseCheck.notOwned, now: now), same(free));
  });

  test('a contagem sobrevive à gravação no banco (toMap/fromMap)', () {
    final s = applyProCheck(pro, PurchaseCheck.notOwned, now: now);
    final back = PurchaseState.fromMap(s.toMap());
    expect(back.isPro, isTrue);
    expect(back.misses, 1);
    expect(PurchaseState.fromMap(const {}).misses, 0);
    expect(PurchaseState.fromMap({...s.toMap(), 'pro_misses': 'x'}).misses, 0);
  });
}
