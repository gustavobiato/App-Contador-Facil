import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../data/ads_consent_service.dart';
import '../data/counting_repository.dart';
import '../data/database.dart';
import '../data/play_purchase_service.dart';
import '../data/purchase_service.dart';
import '../data/settings_repository.dart';
import '../domain/app_settings.dart';
import '../domain/counting_engine.dart';
import '../domain/models.dart';
import '../domain/plan_limits.dart';
import '../domain/purchase_state.dart';
import 'platform_services.dart';

// D-10: Riverpod só para injeção de dependências.

const _uuid = Uuid();

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
});

final repositoryProvider = Provider<CountingRepository>(
  (ref) => CountingRepository(ref.watch(databaseProvider)),
);

final engineProvider = Provider<CountingEngine>(
  (ref) => CountingEngine(newId: _uuid.v4, now: DateTime.now),
);

final idGeneratorProvider = Provider<String Function()>((ref) => _uuid.v4);

final screenAwakeProvider =
    Provider<ScreenAwake>((ref) => const WakelockScreenAwake());

final backupPickerProvider =
    Provider<BackupFilePicker>((ref) => pickBackupFileFromDevice);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(databaseProvider)),
);

final settingsProvider = StreamProvider<AppSettings>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(),
);

/// Atalho síncrono: padrão enquanto o banco carrega.
final currentSettingsProvider = Provider<AppSettings>(
  (ref) => ref.watch(settingsProvider).valueOrNull ?? const AppSettings(),
);

/// Em depuração o Pro é simulado (testar limites sem pagar). Para testar o
/// Billing de verdade num build de depuração: `--dart-define=BILLING_ENABLED=true`.
/// Em release a loja é sempre a real.
const billingEnabled = bool.fromEnvironment('BILLING_ENABLED');

final purchaseServiceProvider = Provider<PurchaseService>((ref) {
  if (kDebugMode && !billingEnabled) return const DebugPurchaseService();
  final service = PlayPurchaseService();
  ref.onDispose(service.dispose);
  return service;
});

/// Grava o Pro quando a loja confirma uma compra fora da tela Pro (pagamento
/// que estava pendente e foi aprovado depois). Ativado na raiz do app.
final proSyncProvider = Provider<void>((ref) {
  final service = ref.watch(purchaseServiceProvider);
  final sub = service.lateGrants.listen((_) {
    ref.read(settingsRepositoryProvider).savePurchase(
          PurchaseState.pro(source: service.source, at: DateTime.now()),
        );
  });
  ref.onDispose(sub.cancel);
});

/// Confere uma vez por abertura se a loja ainda reconhece o Pro (reembolso).
/// Só mexe em Pro gravado pela própria loja (`play`) e só revoga depois de
/// [proRevokeAfterMisses] respostas seguidas "sem compra". Ativado na raiz.
final proRecheckProvider = FutureProvider<void>((ref) async {
  final service = ref.read(purchaseServiceProvider);
  // `read`, não `watch`: uma conferência por abertura, mesmo que a gravação
  // do resultado mude o estado da compra.
  final state = await ref.read(purchaseStateProvider.future);
  if (!state.isPro || state.source != service.source) return;
  final check = await service.checkPro();
  final next = applyProCheck(state, check, now: DateTime.now());
  if (!identical(next, state)) {
    await ref.read(settingsRepositoryProvider).savePurchase(next);
  }
});

final purchaseStateProvider = StreamProvider<PurchaseState>(
  (ref) => ref.watch(settingsRepositoryProvider).watchPurchase(),
);

final isProProvider = Provider<bool>(
  (ref) => ref.watch(purchaseStateProvider).valueOrNull?.isPro ?? false,
);

final planLimitsProvider = Provider<PlanLimits>(
  (ref) => ref.watch(isProProvider) ? PlanLimits.pro : PlanLimits.free,
);

final productProvider = FutureProvider<ProductInfo?>(
  (ref) => ref.watch(purchaseServiceProvider).loadProduct(),
);

/// Anúncios ficam desligados por padrão (teste fechado inicial, seção 11.1).
/// Ligar com `--dart-define=ADS_ENABLED=true`.
const adsEnabled = bool.fromEnvironment('ADS_ENABLED');

/// Unidade de banner. O padrão é a unidade de TESTE do Google; a de produção
/// entra só na compilação: `--dart-define=ADMOB_BANNER_ID=ca-app-pub-.../...`
/// (nunca no Git).
const adBannerUnitId = String.fromEnvironment(
  'ADMOB_BANNER_ID',
  defaultValue: 'ca-app-pub-3940256099942544/6300978111',
);

final adsEnabledProvider = Provider<bool>((ref) => adsEnabled);
final adBannerUnitIdProvider = Provider<String>((ref) => adBannerUnitId);

final adsConsentServiceProvider =
    Provider<AdsConsentService>((ref) => const AdMobConsentService());

/// Consentimento (UMP) + início do SDK. Só roda com anúncios ligados e fora do
/// Pro; quem é Pro nunca vê o formulário. Começa quando a Início pergunta pela
/// primeira vez (o app sempre abre nela, nunca na contagem).
final adsConsentProvider = FutureProvider<bool>((ref) async {
  if (!ref.watch(adsEnabledProvider)) return false;
  // Espera o estado da compra carregar para não incomodar quem já é Pro.
  await ref.watch(purchaseStateProvider.future);
  if (ref.read(isProProvider)) return false;
  return ref.read(adsConsentServiceProvider).prepare();
});

/// `true` quando o consentimento foi resolvido e o SDK já pode pedir anúncio.
final adsConsentReadyProvider = Provider<bool>(
  (ref) => ref.watch(adsConsentProvider).valueOrNull ?? false,
);

/// Mostra "Opções de privacidade dos anúncios" nas Configurações quando o UMP
/// exige esse atalho.
final adsPrivacyOptionsProvider = FutureProvider<bool>((ref) async {
  if (!await ref.watch(adsConsentProvider.future)) return false;
  return ref.read(adsConsentServiceProvider).privacyOptionsRequired();
});

final groupsProvider = StreamProvider<List<CounterGroup>>(
  (ref) => ref.watch(repositoryProvider).watchGroups(),
);

final countersProvider = StreamProvider<List<Counter>>(
  (ref) => ref.watch(repositoryProvider).watchActiveCounters(),
);

final archivedCountersProvider = StreamProvider<List<Counter>>(
  (ref) => ref.watch(repositoryProvider).watchArchivedCounters(),
);

final sessionsProvider = StreamProvider.family<List<Session>, String>(
  (ref, counterId) => ref.watch(repositoryProvider).watchSessions(counterId),
);

/// Versão gravada no manifesto do backup. Manter igual ao pubspec.
const appVersion = '0.1.0';
