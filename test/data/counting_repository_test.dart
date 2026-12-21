import 'package:contador_facil/data/counting_repository.dart';
import 'package:contador_facil/data/database.dart';
import 'package:contador_facil/data/settings_repository.dart';
import 'package:contador_facil/domain/purchase_state.dart';
import 'package:contador_facil/domain/backup_codec.dart';
import 'package:contador_facil/domain/counting_engine.dart';
import 'package:contador_facil/domain/ledger.dart';
import 'package:contador_facil/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Integração com SQLite em memória. Requer `dart run build_runner build`.
void main() {
  late AppDatabase db;
  late CountingRepository repo;
  late CountingEngine engine;
  var id = 0;

  final counter = Counter(
    id: 'c1',
    name: 'Portaria',
    createdAt: DateTime(2026, 12, 20),
    updatedAt: DateTime(2026, 12, 20),
  );

  setUp(() async {
    db = AppDatabase.memory();
    repo = CountingRepository(db);
    engine = CountingEngine(newId: () => 'id${id++}', now: DateTime.now);
    await repo.upsertCounter(counter);
  });

  tearDown(() => db.close());

  Future<(Session, List<CountEvent>)> apply(
    Session s,
    List<CountEvent> events,
    CountCommand cmd,
  ) async {
    final plan = engine.plan(s, events, cmd);
    await repo.applyPlan(s, plan);
    return (
      plan.session,
      [
        ...events.where((e) => !plan.deleteEventIds.contains(e.id)),
        ...plan.insert,
      ],
    );
  }

  test('abre a mesma sessão em vez de criar outra (RF-06)', () async {
    final (a, _) = await repo.openOrStart(counter, engine);
    final (b, _) = await repo.openOrStart(counter, engine);
    expect(b.id, a.id);
  });

  test('eventos gravados reproduzem o saldo após reabrir (RN-06/RN-07)',
      () async {
    var (s, ev) = await repo.openOrStart(counter, engine);
    (s, ev) = await apply(s, ev, const Increment(5));
    (s, ev) = await apply(s, ev, const Undo());
    (s, ev) = await apply(s, ev, const Increment(2));

    final reopened = await repo.openSession(counter.id);
    final stored = await repo.events(s.id);
    expect(reopened!.currentBalance, 2);
    expect(Ledger.balance(0, stored), 2);
    expect(stored.map((e) => e.seq), [1, 2, 3, 4]);
  });

  test('plano sobre estado desatualizado é recusado sem gravar', () async {
    final (s, ev) = await repo.openOrStart(counter, engine);
    await apply(s, ev, const Increment(1));
    // Mesmo estado de antes do primeiro toque: simula toque duplicado.
    final stale = engine.plan(s, ev, const Increment(1));
    await expectLater(
      repo.applyPlan(s, stale),
      throwsA(isA<StaleSessionException>()),
    );
    expect(await repo.events(s.id), hasLength(2));
  });

  test('backup restaura em base limpa (RF-12)', () async {
    var (s, ev) = await repo.openOrStart(counter, engine);
    (s, ev) = await apply(s, ev, const Increment(3));
    (s, ev) = await apply(s, ev, const EndSession());

    final text = BackupCodec.encode(
      await repo.exportAll(),
      appVersion: 'test',
      createdAt: DateTime.now(),
    );
    final (_, data) = BackupCodec.decode(text);

    final fresh = AppDatabase.memory();
    addTearDown(fresh.close);
    final freshRepo = CountingRepository(fresh);
    await freshRepo.replaceAll(data);

    final restored = await freshRepo.session(s.id);
    expect(restored.currentBalance, 3);
    expect(restored.status, SessionStatus.ended);
    expect(await freshRepo.events(s.id), hasLength(ev.length));
  });

  test('excluir contador apaga sessões e eventos em cascata (RN-08)', () async {
    final (s, _) = await repo.openOrStart(counter, engine);
    expect(await repo.counterHasHistory(counter.id), isTrue);

    await repo.deleteCounter(counter.id);
    expect(await repo.events(s.id), isEmpty);
    expect(await repo.counterHasHistory(counter.id), isFalse);
    expect(await repo.watchActiveCounters().first, isEmpty);
  });

  test('10 mil eventos persistidos sem divergência', () async {
    var (s, ev) = await repo.openOrStart(counter, engine);
    await db.transaction(() async {
      for (var i = 0; i < 10000; i++) {
        (s, ev) = await apply(s, ev, const Increment(1));
      }
    });
    final stored = await repo.events(s.id);
    expect(stored, hasLength(10001));
    expect((await repo.session(s.id)).currentBalance, 10000);
    expect(Ledger.balance(0, stored), 10000);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('o banco tem chaves estrangeiras e a cascata funciona sozinha (P-09)',
      () async {
    final (s, _) = await repo.openOrStart(counter, engine);
    for (final table in ['sessions', 'count_events', 'counters']) {
      final fks =
          await db.customSelect("PRAGMA foreign_key_list('$table')").get();
      expect(fks, isNotEmpty, reason: '$table sem chave estrangeira');
    }

    // Sessão órfã é recusada pelo banco.
    await expectLater(
      db.customStatement(
        "INSERT INTO sessions (id, counter_id, status, started_at, "
        "initial_balance, current_balance, auditable) "
        "VALUES ('x', 'nao-existe', 'active', '2026-12-20T00:00:00', 0, 0, 1)",
      ),
      throwsA(anything),
    );

    // Apagar direto no SQL (sem o código do repositório) leva tudo junto.
    await db.customStatement("DELETE FROM counters WHERE id = 'c1'");
    expect(await repo.events(s.id), isEmpty);
    expect(await db.select(db.sessions).get(), isEmpty);
  });

  test('excluir grupo não apaga contadores: voltam para sem grupo (RF-10)',
      () async {
    final now = DateTime(2026, 12, 20);
    await repo.upsertGroup(
        CounterGroup(id: 'g1', name: 'Evento', createdAt: now, updatedAt: now));
    await repo.upsertCounter(counter.copyWith(groupId: 'g1'));
    expect((await repo.counter('c1')).groupId, 'g1');
    expect(await repo.watchGroups().first, hasLength(1));

    await repo.deleteGroup('g1');
    expect(await repo.watchGroups().first, isEmpty);
    final after = await repo.counter('c1');
    expect(after.groupId, isNull);
    expect(after.name, 'Portaria');
  });

  test('grupos entram no backup e voltam na restauração', () async {
    final now = DateTime(2026, 12, 20);
    await repo.upsertGroup(
        CounterGroup(id: 'g1', name: 'Evento', createdAt: now, updatedAt: now));
    await repo.upsertCounter(counter.copyWith(groupId: 'g1'));
    await repo.openOrStart(counter, engine);

    final (_, data) = BackupCodec.decode(BackupCodec.encode(
      await repo.exportAll(),
      appVersion: 'test',
      createdAt: now,
    ));
    final fresh = AppDatabase.memory();
    addTearDown(fresh.close);
    final freshRepo = CountingRepository(fresh);
    await freshRepo.replaceAll(data);
    expect(await freshRepo.watchGroups().first, hasLength(1));
    expect((await freshRepo.counter('c1')).groupId, 'g1');
  });

  test('estado Pro persiste e voltar a grátis limpa tudo', () async {
    final settings = SettingsRepository(db);
    expect((await settings.watchPurchase().first).isPro, isFalse);

    await settings.savePurchase(
        PurchaseState.pro(source: 'play', at: DateTime.utc(2026, 12, 20)));
    final pro = await settings.watchPurchase().first;
    expect(pro.isPro, isTrue);
    expect(pro.source, 'play');

    await settings.savePurchase(const PurchaseState());
    final free = await settings.watchPurchase().first;
    expect(free.isPro, isFalse);
    expect(free.source, isNull);
    expect(free.verifiedAt, isNull);
  });

  test('apagar todos os dados limpa a contagem e mantém configurações',
      () async {
    final settings = SettingsRepository(db);
    await settings.savePurchase(
        PurchaseState.pro(source: 'play', at: DateTime.utc(2026, 12, 20)));
    await repo.openOrStart(counter, engine);

    await repo.deleteAllData();

    expect(await repo.watchActiveCounters().first, isEmpty);
    expect(await repo.watchGroups().first, isEmpty);
    expect(await repo.openSession(counter.id), isNull);
    expect((await settings.watchPurchase().first).isPro, isTrue);
  });
}
