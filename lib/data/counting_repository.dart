import 'package:drift/drift.dart';

import '../domain/backup_codec.dart';
import '../domain/counting_engine.dart';
import '../domain/models.dart';
import 'database.dart';

class StaleSessionException implements Exception {
  const StaleSessionException();
  @override
  String toString() => 'A sessão mudou em outro lugar; recarregue.';
}

/// Persistência de contadores, sessões e eventos.
/// Todo comando de contagem é gravado por [applyPlan] em transação (RN-06).
class CountingRepository {
  CountingRepository(this.db);

  final AppDatabase db;

  // ---------- Contadores (RF-01) ----------

  Stream<List<Counter>> watchActiveCounters() {
    final q = db.select(db.counters)
      ..where((c) => c.archived.equals(false))
      ..orderBy([(c) => OrderingTerm.desc(c.updatedAt)]);
    return q.watch().map((rows) => rows.map(_counter).toList());
  }

  Stream<List<Counter>> watchArchivedCounters() {
    final q = db.select(db.counters)
      ..where((c) => c.archived.equals(true))
      ..orderBy([(c) => OrderingTerm.asc(c.name)]);
    return q.watch().map((rows) => rows.map(_counter).toList());
  }

  Future<int> countActiveCounters() async {
    final count = db.counters.id.count();
    final q = db.selectOnly(db.counters)
      ..addColumns([count])
      ..where(db.counters.archived.equals(false));
    return (await q.getSingle()).read(count) ?? 0;
  }

  Future<void> upsertCounter(Counter c) =>
      db.into(db.counters).insertOnConflictUpdate(_counterCompanion(c));

  Future<Counter> counter(String id) async => _counter(
      await (db.select(db.counters)..where((c) => c.id.equals(id))).getSingle());

  /// RN-08: a interface confirma antes; aqui só apaga (cascata nas sessões).
  /// RN-08: apagar um contador apaga suas sessões e eventos. A exclusão é
  /// explícita (numa transação) para não depender só do `ON DELETE CASCADE`.
  Future<void> deleteCounter(String counterId) => db.transaction(() async {
        final sessionIds = (await (db.select(db.sessions)
                  ..where((s) => s.counterId.equals(counterId)))
                .get())
            .map((s) => s.id)
            .toList();
        if (sessionIds.isNotEmpty) {
          await (db.delete(db.countEvents)
                ..where((e) => e.sessionId.isIn(sessionIds)))
              .go();
          await (db.delete(db.sessions)
                ..where((s) => s.counterId.equals(counterId)))
              .go();
        }
        await (db.delete(db.counters)..where((c) => c.id.equals(counterId))).go();
      });

  Future<bool> counterHasHistory(String counterId) async {
    final q = db.select(db.sessions)
      ..where((s) => s.counterId.equals(counterId))
      ..limit(1);
    return (await q.getSingleOrNull()) != null;
  }

  // ---------- Grupos (RF-10) ----------

  Stream<List<CounterGroup>> watchGroups() {
    final q = db.select(db.counterGroups)
      ..orderBy([(g) => OrderingTerm.asc(g.sortOrder), (g) => OrderingTerm.asc(g.name)]);
    return q.watch().map((rows) => rows.map(_group).toList());
  }

  Future<void> upsertGroup(CounterGroup g) =>
      db.into(db.counterGroups).insertOnConflictUpdate(_groupCompanion(g));

  /// Os contadores do grupo não são apagados: voltam para "Sem grupo".
  Future<void> deleteGroup(String groupId) => db.transaction(() async {
        await (db.update(db.counters)..where((c) => c.groupId.equals(groupId)))
            .write(const CountersCompanion(groupId: Value(null)));
        await (db.delete(db.counterGroups)..where((g) => g.id.equals(groupId)))
            .go();
      });

  Future<void> setArchived(Counter c, {required bool archived}) =>
      upsertCounter(c.copyWith(archived: archived, updatedAt: DateTime.now()));

  // ---------- Sessões (RF-06) ----------

  /// Sessões do contador, da mais recente para a mais antiga.
  Stream<List<Session>> watchSessions(String counterId) {
    final q = db.select(db.sessions)
      ..where((s) => s.counterId.equals(counterId))
      ..orderBy([(s) => OrderingTerm.desc(s.startedAt)]);
    return q.watch().map((rows) => rows.map(_session).toList());
  }

  Future<Session> session(String sessionId) async => _session(
      await (db.select(db.sessions)..where((s) => s.id.equals(sessionId)))
          .getSingle());

  Future<Session?> openSession(String counterId) async {
    final q = db.select(db.sessions)
      ..where((s) =>
          s.counterId.equals(counterId) &
          s.status.isNotValue(SessionStatus.ended.code))
      ..orderBy([(s) => OrderingTerm.desc(s.startedAt)])
      ..limit(1);
    final row = await q.getSingleOrNull();
    return row == null ? null : _session(row);
  }

  Future<List<CountEvent>> events(String sessionId) async {
    final q = db.select(db.countEvents)
      ..where((e) => e.sessionId.equals(sessionId))
      ..orderBy([(e) => OrderingTerm.asc(e.seq)]);
    return (await q.get()).map(_event).toList();
  }

  /// Retoma a sessão aberta do contador ou inicia uma nova.
  Future<(Session, List<CountEvent>)> openOrStart(
    Counter counter,
    CountingEngine engine,
  ) {
    return db.transaction(() async {
      final open = await openSession(counter.id);
      if (open != null) return (open, await events(open.id));
      final created = engine.startSession(counter);
      await db.into(db.sessions).insert(_sessionCompanion(created.session));
      await db.into(db.countEvents).insert(_eventCompanion(created.startEvent));
      return (created.session, [created.startEvent]);
    });
  }

  /// Grava o plano atomicamente. Confere se a sessão no banco ainda está no
  /// estado esperado; se não, aborta sem gravar nada.
  Future<void> applyPlan(Session before, CommandPlan plan) {
    return db.transaction(() async {
      final row = await (db.select(db.sessions)
            ..where((s) => s.id.equals(before.id)))
          .getSingle();
      if (row.status != before.status.code ||
          row.currentBalance != before.currentBalance) {
        throw const StaleSessionException();
      }
      for (final id in plan.deleteEventIds) {
        await (db.delete(db.countEvents)..where((e) => e.id.equals(id))).go();
      }
      for (final e in plan.insert) {
        await db.into(db.countEvents).insert(_eventCompanion(e));
      }
      await (db.update(db.sessions)..where((s) => s.id.equals(before.id)))
          .write(SessionsCompanion(
        status: Value(plan.session.status.code),
        currentBalance: Value(plan.session.currentBalance),
        endedAt: Value(plan.session.endedAt),
      ));
    });
  }

  // ---------- Backup (RF-12) ----------

  Future<BackupData> exportAll() => db.transaction(() async {
        final groups = await db.select(db.counterGroups).get();
        final counters = await db.select(db.counters).get();
        final sessions = await db.select(db.sessions).get();
        final events = await (db.select(db.countEvents)
              ..orderBy([
                (e) => OrderingTerm.asc(e.sessionId),
                (e) => OrderingTerm.asc(e.seq),
              ]))
            .get();
        return BackupData(
          groups: groups.map(_group).toList(),
          counters: counters.map(_counter).toList(),
          sessions: sessions.map(_session).toList(),
          events: events.map(_event).toList(),
        );
      });

  /// Substitui toda a base pelos dados já validados por [BackupCodec.decode].
  /// Tudo numa transação: se algo falhar, a base anterior fica intacta.
  Future<void> replaceAll(BackupData d) => db.transaction(() async {
        await db.delete(db.countEvents).go();
        await db.delete(db.sessions).go();
        await db.delete(db.counters).go();
        await db.delete(db.counterGroups).go();
        await db.batch((b) {
          b.insertAll(db.counterGroups, d.groups.map(_groupCompanion));
          b.insertAll(db.counters, d.counters.map(_counterCompanion));
          b.insertAll(db.sessions, d.sessions.map(_sessionCompanion));
          b.insertAll(db.countEvents, d.events.map(_eventCompanion));
        });
      });

  /// Apaga contadores, grupos, sessões e eventos (seção 14: "excluir todos os
  /// dados locais"). Configurações e estado Pro ficam: não são dados de contagem.
  Future<void> deleteAllData() => replaceAll(const BackupData(
        groups: [],
        counters: [],
        sessions: [],
        events: [],
      ));

  // ---------- Mapeamento ----------

  CounterGroup _group(CounterGroupRow r) => CounterGroup(
        id: r.id,
        name: r.name,
        sortOrder: r.sortOrder,
        createdAt: r.createdAt,
        updatedAt: r.updatedAt,
      );

  CounterGroupsCompanion _groupCompanion(CounterGroup g) =>
      CounterGroupsCompanion.insert(
        id: g.id,
        name: g.name,
        sortOrder: Value(g.sortOrder),
        createdAt: g.createdAt,
        updatedAt: g.updatedAt,
      );

  Counter _counter(CounterRow r) => Counter(
        id: r.id,
        groupId: r.groupId,
        name: r.name,
        colorValue: r.colorValue,
        step: r.step,
        initialValue: r.initialValue,
        auditable: r.auditable,
        soundEnabled: r.soundEnabled,
        vibrationEnabled: r.vibrationEnabled,
        archived: r.archived,
        createdAt: r.createdAt,
        updatedAt: r.updatedAt,
      );

  Session _session(SessionRow r) => Session(
        id: r.id,
        counterId: r.counterId,
        status: SessionStatus.fromCode(r.status),
        startedAt: r.startedAt,
        endedAt: r.endedAt,
        initialBalance: r.initialBalance,
        currentBalance: r.currentBalance,
        auditable: r.auditable,
      );

  CountEvent _event(CountEventRow r) => CountEvent(
        id: r.id,
        sessionId: r.sessionId,
        seq: r.seq,
        type: EventType.fromCode(r.type),
        amount: r.amount,
        at: r.at,
        revertsEventId: r.revertsEventId,
        note: r.note,
      );

  CountersCompanion _counterCompanion(Counter c) => CountersCompanion.insert(
        id: c.id,
        groupId: Value(c.groupId),
        name: c.name,
        colorValue: c.colorValue,
        step: Value(c.step),
        initialValue: Value(c.initialValue),
        auditable: Value(c.auditable),
        soundEnabled: Value(c.soundEnabled),
        vibrationEnabled: Value(c.vibrationEnabled),
        archived: Value(c.archived),
        createdAt: c.createdAt,
        updatedAt: c.updatedAt,
      );

  SessionsCompanion _sessionCompanion(Session s) => SessionsCompanion.insert(
        id: s.id,
        counterId: s.counterId,
        status: s.status.code,
        startedAt: s.startedAt,
        endedAt: Value(s.endedAt),
        initialBalance: s.initialBalance,
        currentBalance: s.currentBalance,
        auditable: s.auditable,
      );

  CountEventsCompanion _eventCompanion(CountEvent e) =>
      CountEventsCompanion.insert(
        id: e.id,
        sessionId: e.sessionId,
        seq: e.seq,
        type: e.type.code,
        amount: Value(e.amount),
        at: e.at,
        revertsEventId: Value(e.revertsEventId),
        note: Value(e.note),
      );
}
