import 'package:contador_facil/app/providers.dart';
import 'package:contador_facil/domain/ad_policy.dart';
import 'package:contador_facil/features/ads/ad_slot.dart';
import 'package:contador_facil/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

/// Faixa de anúncio e atalho de privacidade (RN-10), com banner de mentira.
void main() {
  const stub = Key('banner-falso');

  List<Override> adsOn({bool consent = true}) => [
        adsEnabledProvider.overrideWithValue(true),
        adsConsentReadyProvider.overrideWithValue(consent),
        adBannerBuilderProvider.overrideWithValue(
          (_) => const SizedBox(key: stub, height: 50),
        ),
      ];

  Future<ScreenEnv> show(
    WidgetTester tester,
    AdSurface surface, {
    bool isPro = false,
    List<Override>? overrides,
  }) async {
    final env = await startEnv(tester);
    await tester.pumpWidget(appFor(
      env,
      Scaffold(bottomNavigationBar: AdSlot(surface: surface)),
      isPro: isPro,
      overrides: overrides ?? adsOn(),
    ));
    await settle(tester);
    return env;
  }

  testWidgets('Início e Configurações mostram o banner', (tester) async {
    final env = await show(tester, AdSurface.home);
    expect(find.byKey(stub), findsOneWidget);
    await env.close(tester);
  });

  testWidgets('contagem nunca mostra, mesmo com tudo ligado (RN-10)', (tester) async {
    final env = await show(tester, AdSurface.counting);
    expect(find.byKey(stub), findsNothing);
    await env.close(tester);
  });

  testWidgets('Pro não vê banner', (tester) async {
    final env = await show(tester, AdSurface.home, isPro: true);
    expect(find.byKey(stub), findsNothing);
    await env.close(tester);
  });

  testWidgets('sem consentimento não há banner', (tester) async {
    final env = await show(tester, AdSurface.home, overrides: adsOn(consent: false));
    expect(find.byKey(stub), findsNothing);
    await env.close(tester);
  });

  testWidgets('build sem anúncios não há banner', (tester) async {
    final env = await show(tester, AdSurface.home, overrides: const []);
    expect(find.byKey(stub), findsNothing);
    await env.close(tester);
  });

  group('Opções de privacidade dos anúncios', () {
    Future<(ScreenEnv, FakeAdsConsent)> openSettings(
      WidgetTester tester, {
      required bool required,
    }) async {
      useTallScreen(tester);
      final env = await startEnv(tester);
      final service = FakeAdsConsent(optionsRequired: required);
      await tester.pumpWidget(appFor(
        env,
        const SettingsScreen(),
        overrides: [
          ...adsOn(),
          adsConsentProvider.overrideWith((ref) async => true),
          adsConsentServiceProvider.overrideWithValue(service),
        ],
      ));
      await settle(tester);
      return (env, service);
    }

    testWidgets('aparece quando o UMP exige e abre o formulário', (tester) async {
      final (env, service) = await openSettings(tester, required: true);
      final tile = find.text('Opções de privacidade dos anúncios');
      expect(tile, findsOneWidget);
      await tester.tap(tile);
      await tester.pump();
      expect(service.optionsShown, 1);
      await env.close(tester);
    });

    testWidgets('não aparece quando o UMP não exige', (tester) async {
      final (env, _) = await openSettings(tester, required: false);
      expect(find.text('Opções de privacidade dos anúncios'), findsNothing);
      await env.close(tester);
    });
  });
}
