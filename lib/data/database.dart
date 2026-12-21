import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

// Esquema v1 (seção 8 da proposta). Gerar com:
// dart run build_runner build --delete-conflicting-outputs

@DataClassName('CounterGroupRow')
class CounterGroups extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('CounterRow')
class Counters extends Table {
  TextColumn get id => text()();
  TextColumn get groupId => text().nullable()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get colorValue => integer()();
  IntColumn get step => integer().withDefault(const Constant(1))();
  IntColumn get initialValue => integer().withDefault(const Constant(0))();
  BoolColumn get auditable => boolean().withDefault(const Constant(true))();
  BoolColumn get soundEnabled => boolean().withDefault(const Constant(false))();
  BoolColumn get vibrationEnabled =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  // P-09: `references()` não gerou o SQL de chave estrangeira; declaradas aqui.
  @override
  List<String> get customConstraints => [
        'FOREIGN KEY (group_id) REFERENCES counter_groups (id) ON DELETE SET NULL',
      ];
}

@DataClassName('SessionRow')
class Sessions extends Table {
  TextColumn get id => text()();
  TextColumn get counterId => text()();
  TextColumn get status => text()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get initialBalance => integer()();
  IntColumn get currentBalance => integer()();
  BoolColumn get auditable => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
        'FOREIGN KEY (counter_id) REFERENCES counters (id) ON DELETE CASCADE',
      ];
}

@DataClassName('CountEventRow')
class CountEvents extends Table {
  TextColumn get id => text()();
  TextColumn get sessionId => text()();
  IntColumn get seq => integer()();
  TextColumn get type => text()();
  IntColumn get amount => integer().withDefault(const Constant(0))();
  DateTimeColumn get at => dateTime()();
  TextColumn get revertsEventId => text().nullable()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
        'FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE CASCADE',
      ];

  /// D-03: impede eventos duplicados na mesma posição.
  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {sessionId, seq},
      ];
}

/// Configurações (tema, som, volume, tela ativa, consentimentos) em chave/valor.
@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(tables: [CounterGroups, Counters, Sessions, CountEvents, Settings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// Chaves estrangeiras (cascata da RN-08) precisam ser ligadas ao abrir a
  /// conexão: o SQLite ignora `PRAGMA foreign_keys` dentro de transação, e o
  /// Drift executa `beforeOpen` dentro de uma.
  static const _enableForeignKeys = 'PRAGMA foreign_keys = ON';

  factory AppDatabase.open() => AppDatabase(driftDatabase(
        name: 'contador_facil',
        native: DriftNativeOptions(setup: (raw) => raw.execute(_enableForeignKeys)),
      ));

  /// Banco em memória com as mesmas regras do real (testes).
  factory AppDatabase.memory() => AppDatabase(
        NativeDatabase.memory(setup: (raw) => raw.execute(_enableForeignKeys)),
      );

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await customStatement(
            'CREATE INDEX idx_events_session_seq ON count_events (session_id, seq)',
          );
          await customStatement(
            'CREATE INDEX idx_sessions_counter ON sessions (counter_id, started_at)',
          );
        },
        beforeOpen: (details) async {
          // Confere que a conexão abriu com chaves estrangeiras ligadas.
          final rows = await customSelect('PRAGMA foreign_keys').get();
          assert(rows.single.read<int>('foreign_keys') == 1,
              'foreign_keys desligado: cascatas não funcionariam');
        },
      );
}
