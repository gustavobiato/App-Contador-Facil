import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../data/counting_repository.dart';
import '../data/database.dart';
import '../data/purchase_service.dart';
import '../data/settings_repository.dart';
import '../domain/app_settings.dart';
import '../domain/counting_engine.dart';
import '../domain/models.dart';
import '../domain/plan_limits.dart';
import '../domain/purchase_state.dart';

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

final purchaseServiceProvider = Provider<PurchaseService>(
  (ref) => kDebugMode ? const DebugPurchaseService() : const StubPurchaseService(),
);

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
