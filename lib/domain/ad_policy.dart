/// Telas do app, para decidir onde anúncio pode aparecer.
enum AdSurface {
  home,
  settings,
  counting,
  history,
  sessionSummary,
  counterForm,
  pro,
  welcome,
}

/// Política de publicidade (RN-10, seção 11.1 da proposta).
abstract final class AdPolicy {
  /// Banner só na Início e nas Configurações, nunca com a versão Pro, e só
  /// com anúncios ligados na compilação e consentimento resolvido.
  /// Tela de contagem, criar/encerrar/exportar sessão: nunca.
  static bool allowsBanner({
    required AdSurface surface,
    required bool isPro,
    required bool adsEnabled,
    required bool consentReady,
  }) {
    if (!adsEnabled || !consentReady || isPro) return false;
    return surface == AdSurface.home || surface == AdSurface.settings;
  }

  /// Intersticial é proibido em todo o MVP.
  static const allowsInterstitial = false;
}
