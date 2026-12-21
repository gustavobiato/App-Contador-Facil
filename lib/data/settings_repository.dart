import 'package:drift/drift.dart';

import '../domain/app_settings.dart';
import '../domain/purchase_state.dart';
import 'database.dart';

/// Persistência das configurações em chave/valor (tabela `settings`).
class SettingsRepository {
  SettingsRepository(this.db);

  final AppDatabase db;

  Stream<AppSettings> watch() => db.select(db.settings).watch().map(
        (rows) => AppSettings.fromMap({for (final r in rows) r.key: r.value}),
      );

  Future<void> save(AppSettings s) => db.batch((b) {
        b.insertAllOnConflictUpdate(
          db.settings,
          [
            for (final e in s.toMap().entries)
              SettingsCompanion.insert(key: e.key, value: e.value),
          ],
        );
      });

  Stream<PurchaseState> watchPurchase() => db.select(db.settings).watch().map(
        (rows) => PurchaseState.fromMap({for (final r in rows) r.key: r.value}),
      );

  Future<void> savePurchase(PurchaseState p) => db.batch((b) {
        b.insertAllOnConflictUpdate(
          db.settings,
          [
            for (final e in p.toMap().entries)
              SettingsCompanion.insert(key: e.key, value: e.value),
          ],
        );
      });
}
