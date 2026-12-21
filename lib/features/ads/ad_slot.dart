import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../domain/ad_policy.dart';

/// Único ponto de entrada de banner no app. Pergunta à [AdPolicy] e não
/// desenha nada quando não pode: Pro, build sem anúncios, consentimento
/// pendente ou tela fora de Início/Configurações (RN-10).
///
/// Nunca usar na pasta `features/counting` (há teste que trava isso).
/// Usar como `bottomNavigationBar` para não deslocar os controles.
class AdSlot extends ConsumerWidget {
  const AdSlot({super.key, required this.surface});
  final AdSurface surface;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowed = AdPolicy.allowsBanner(
      surface: surface,
      isPro: ref.watch(isProProvider),
      adsEnabled: adsEnabled,
      consentReady: ref.watch(adsConsentReadyProvider),
    );
    if (!allowed) return const SizedBox.shrink();
    // TODO(etapa 5): trocar pelo BannerAd do google_mobile_ads.
    return SafeArea(
      child: Container(
        height: 50,
        alignment: Alignment.center,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Text('Anúncio'),
      ),
    );
  }
}
