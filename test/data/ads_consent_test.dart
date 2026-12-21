import 'package:contador_facil/app/providers.dart';
import 'package:contador_facil/domain/purchase_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/test_support.dart';

/// Consentimento de anúncios (UMP): quando roda e quando nunca roda (RN-10, Pro).
void main() {
  ProviderContainer containerWith(
    FakeAdsConsent service, {
    bool enabled = true,
    PurchaseState purchase = const PurchaseState(),
  }) {
    final c = ProviderContainer(overrides: [
      adsEnabledProvider.overrideWithValue(enabled),
      purchaseStateProvider.overrideWith((ref) => Stream.value(purchase)),
      adsConsentServiceProvider.overrideWithValue(service),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('com anúncios ligados e plano grátis: pede consentimento e libera', () async {
    final service = FakeAdsConsent();
    final c = containerWith(service);
    expect(c.read(adsConsentReadyProvider), isFalse, reason: 'antes de resolver');
    expect(await c.read(adsConsentProvider.future), isTrue);
    expect(c.read(adsConsentReadyProvider), isTrue);
    expect(service.prepared, 1);
  });

  test('consentimento negado: não libera anúncio', () async {
    final service = FakeAdsConsent(canRequest: false);
    final c = containerWith(service);
    expect(await c.read(adsConsentProvider.future), isFalse);
    expect(c.read(adsConsentReadyProvider), isFalse);
  });

  test('build sem anúncios: nunca toca no SDK', () async {
    final service = FakeAdsConsent();
    final c = containerWith(service, enabled: false);
    expect(await c.read(adsConsentProvider.future), isFalse);
    expect(service.prepared, 0);
  });

  test('Pro nunca vê o formulário de consentimento', () async {
    final service = FakeAdsConsent();
    final c = containerWith(
      service,
      purchase: PurchaseState.pro(source: 'test', at: DateTime(2026, 12, 21)),
    );
    expect(await c.read(adsConsentProvider.future), isFalse);
    expect(await c.read(adsPrivacyOptionsProvider.future), isFalse);
    expect(service.prepared, 0);
  });

  test('atalho de privacidade só quando o UMP exige', () async {
    final required = containerWith(FakeAdsConsent(optionsRequired: true));
    expect(await required.read(adsPrivacyOptionsProvider.future), isTrue);

    final notRequired = containerWith(FakeAdsConsent());
    expect(await notRequired.read(adsPrivacyOptionsProvider.future), isFalse);
  });

  test('sem consentimento não há atalho de privacidade', () async {
    final c = containerWith(
      FakeAdsConsent(canRequest: false, optionsRequired: true),
    );
    expect(await c.read(adsPrivacyOptionsProvider.future), isFalse);
  });
}
