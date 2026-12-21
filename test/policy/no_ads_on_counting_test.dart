import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Trava de regressão da RN-10: nada de anúncio na pasta da tela de contagem.
/// Roda a partir da raiz do projeto (`flutter test`).
void main() {
  test('features/counting não referencia anúncios', () {
    final dir = Directory('lib/features/counting');
    expect(dir.existsSync(), isTrue);
    final forbidden = [
      'AdSlot',
      'google_mobile_ads',
      'BannerAd',
      'InterstitialAd',
      'RewardedAd',
    ];
    for (final f in dir.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final text = f.readAsStringSync();
      for (final word in forbidden) {
        expect(text.contains(word), isFalse,
            reason: '${f.path} menciona $word (RN-10)');
      }
    }
  });

  test('intersticiais e anúncios recompensados não existem no app', () {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final text = f.readAsStringSync();
      expect(text.contains('InterstitialAd'), isFalse, reason: f.path);
      expect(text.contains('RewardedAd'), isFalse, reason: f.path);
    }
  });
}
