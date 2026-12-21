import 'dart:typed_data';

import 'package:contador_facil/app/platform_services.dart';
import 'package:contador_facil/app/providers.dart';
import 'package:contador_facil/data/ads_consent_service.dart';
import 'package:contador_facil/data/counting_repository.dart';
import 'package:contador_facil/data/database.dart';
import 'package:contador_facil/domain/app_settings.dart';
import 'package:contador_facil/domain/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tela ligada falsa: só conta as chamadas.
class FakeScreenAwake implements ScreenAwake {
  int enabled = 0;
  int disabled = 0;

  @override
  Future<void> enable() async => enabled++;

  @override
  Future<void> disable() async => disabled++;
}

/// Consentimento de anúncios falso: só conta as chamadas.
class FakeAdsConsent implements AdsConsentService {
  FakeAdsConsent({this.canRequest = true, this.optionsRequired = false});

  final bool canRequest;
  final bool optionsRequired;
  int prepared = 0;
  int optionsShown = 0;

  @override
  Future<bool> prepare() async {
    prepared++;
    return canRequest;
  }

  @override
  Future<bool> privacyOptionsRequired() async => optionsRequired;

  @override
  Future<void> showPrivacyOptions() async => optionsShown++;
}

/// Banco real em memória + plugins falsos para testar telas.
class ScreenEnv {
  ScreenEnv(this.db) : repo = CountingRepository(db);

  final AppDatabase db;
  final CountingRepository repo;
  final awake = FakeScreenAwake();

  /// Arquivo que o "seletor de backup" devolve (`null` = usuário desistiu).
  Uint8List? pickedFile;

  Future<void> close(WidgetTester tester) async {
    await tester.runAsync(db.close);
  }
}

final testCounter = Counter(
  id: 'c1',
  name: 'Portaria',
  vibrationEnabled: false, // sem canal de vibração nos testes
  createdAt: DateTime(2026, 12, 20),
  updatedAt: DateTime(2026, 12, 20),
);

/// O banco usa I/O de verdade, que o relógio falso do teste não avança:
/// por isso tudo que toca no banco roda dentro de `runAsync`.
Future<ScreenEnv> startEnv(WidgetTester tester, {Counter? counter}) async {
  final env = await tester.runAsync(() async {
    final e = ScreenEnv(AppDatabase.memory());
    await e.repo.upsertCounter(counter ?? testCounter);
    return e;
  });
  return env!;
}

Widget appFor(
  ScreenEnv env,
  Widget home, {
  AppSettings settings = const AppSettings(),
  bool isPro = false,
  List<Override> overrides = const [],
}) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(env.db),
      screenAwakeProvider.overrideWithValue(env.awake),
      backupPickerProvider.overrideWithValue(() async => env.pickedFile),
      currentSettingsProvider.overrideWithValue(settings),
      isProProvider.overrideWithValue(isPro),
      ...overrides,
    ],
    child: MaterialApp(home: home),
  );
}

/// Deixa o banco responder (tempo real) e depois desenha os quadros.
Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

/// Tela alta para a lista de configurações caber sem rolar.
void useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}
