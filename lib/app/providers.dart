import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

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

/// Anúncios ficam desligados até a integração do AdMob e do consentimento.
/// Ligar com `--dart-define=ADS_ENABLED=true` (não no teste fechado inicial).
const adsEnabled = bool.fromEnvironment('ADS_ENABLED');

/// Vira `true` quando o formulário de consentimento (UMP) estiver integrado.
final adsConsentReadyProvider = Provider<bool>((ref) => false);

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
