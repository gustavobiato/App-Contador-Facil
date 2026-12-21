import 'package:contador_facil/app/providers.dart';
import 'package:contador_facil/data/database.dart';
import 'package:contador_facil/data/purchase_service.dart';
import 'package:contador_facil/domain/purchase_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loja falsa: devolve o resultado combinado e conta as conferências.
class _FakeStore implements PurchaseService {
  _FakeStore(this.result, {this.source = 'play'});
  PurchaseCheck result;
  @override
  final String source;
  int checks = 0;

  @override
  Future<PurchaseCheck> checkPro() async {
    checks++;
    return result;
  }

  @override
  Stream<PurchaseOutcome> get lateGrants => const Stream.empty();
  @override
  Future<ProductInfo?> loadProduct() async => null;
  @override
  Future<PurchaseOutcome> buyPro() async => PurchaseOutcome.unavailable;
  @override
  Future<PurchaseOutcome> restore() async => PurchaseOutcome.unavailable;
}

/// Uma "abertura do app" = um container novo sobre o mesmo banco.
void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.memory());
  tearDown(() => db.close());

  Future<PurchaseState> launch(_FakeStore store) async {
    final c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      purchaseServiceProvider.overrideWithValue(store),
    ]);
    addTearDown(c.dispose);
    await c.read(proRecheckProvider.future);
    return c.read(settingsRepositoryProvider).watchPurchase().first;
  }

  Future<void> seedPro({String source = 'play'}) {
    final c = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
    addTearDown(c.dispose);
    return c.read(settingsRepositoryProvider).savePurchase(
          PurchaseState.pro(source: source, at: DateTime(2026, 12, 1)),
        );
  }

  test('reembolso: o Pro cai na segunda abertura sem a compra', () async {
    await seedPro();
    final store = _FakeStore(PurchaseCheck.notOwned);
    final first = await launch(store);
    expect(first.isPro, isTrue, reason: 'uma ausência só anota a dúvida');
    expect(first.misses, 1);
    final second = await launch(store);
    expect(second.isPro, isFalse);
    expect(store.checks, 2, reason: 'uma conferência por abertura');
  });

  test('loja confirma: segue Pro e zera a dúvida', () async {
    await seedPro();
    final store = _FakeStore(PurchaseCheck.notOwned);
    await launch(store);
    store.result = PurchaseCheck.stillOwned;
    final s = await launch(store);
    expect(s.isPro, isTrue);
    expect(s.misses, 0);
  });

  test('offline/erro nunca tira o Pro', () async {
    await seedPro();
    final store = _FakeStore(PurchaseCheck.unknown);
    for (var i = 0; i < 4; i++) {
      expect((await launch(store)).isPro, isTrue);
    }
  });

  test('Pro de depuração (outra origem) não é conferido na loja', () async {
    await seedPro(source: 'debug');
    final store = _FakeStore(PurchaseCheck.notOwned);
    expect((await launch(store)).isPro, isTrue);
    expect(store.checks, 0);
  });

  test('plano grátis não consulta a loja', () async {
    final store = _FakeStore(PurchaseCheck.notOwned);
    expect((await launch(store)).isPro, isFalse);
    expect(store.checks, 0);
  });
}
