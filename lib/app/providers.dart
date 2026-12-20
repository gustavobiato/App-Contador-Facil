import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../data/counting_repository.dart';
import '../data/database.dart';
import '../domain/counting_engine.dart';
import '../domain/models.dart';
import '../domain/plan_limits.dart';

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

/// Etapa 5 substitui por estado real do Google Play Billing.
final planLimitsProvider = Provider<PlanLimits>((ref) => PlanLimits.free);

final countersProvider = StreamProvider<List<Counter>>(
  (ref) => ref.watch(repositoryProvider).watchActiveCounters(),
);
