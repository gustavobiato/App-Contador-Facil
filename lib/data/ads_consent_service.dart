import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Fronteira com o AdMob/UMP. O app só conhece esta interface, o que deixa os
/// testes de tela e de regra rodarem sem o plugin.
abstract interface class AdsConsentService {
  /// Pede o consentimento (formulário UMP) se for exigido e, só então, inicia o
  /// SDK de anúncios. `true` = já pode pedir anúncios.
  Future<bool> prepare();

  /// O usuário precisa ter um atalho para rever o consentimento (UMP).
  Future<bool> privacyOptionsRequired();

  /// Abre o formulário de opções de privacidade.
  Future<void> showPrivacyOptions();
}

class AdMobConsentService implements AdsConsentService {
  const AdMobConsentService();

  @override
  Future<bool> prepare() async {
    try {
      final updated = Completer<void>();
      void done() {
        if (!updated.isCompleted) updated.complete();
      }

      // A cada abertura do app, como pede o UMP. Se a atualização falhar (sem
      // internet, por exemplo), ainda vale o consentimento guardado antes.
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () {
          ConsentForm.loadAndShowConsentFormIfRequired((FormError? _) => done());
        },
        (FormError _) => done(),
      );
      await updated.future;

      if (!await ConsentInformation.instance.canRequestAds()) return false;
      await MobileAds.instance.initialize();
      return true;
    } catch (e) {
      // Só o tipo do erro: nada de conteúdo do usuário no diagnóstico.
      debugPrint('Anúncios indisponíveis (${e.runtimeType})');
      return false;
    }
  }

  @override
  Future<bool> privacyOptionsRequired() async {
    try {
      final status =
          await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
      return status == PrivacyOptionsRequirementStatus.required;
    } catch (e) {
      debugPrint('Opções de privacidade indisponíveis (${e.runtimeType})');
      return false;
    }
  }

  @override
  Future<void> showPrivacyOptions() async {
    try {
      final closed = Completer<void>();
      ConsentForm.showPrivacyOptionsForm((FormError? _) {
        if (!closed.isCompleted) closed.complete();
      });
      await closed.future;
    } catch (e) {
      debugPrint('Opções de privacidade falharam (${e.runtimeType})');
    }
  }
}
