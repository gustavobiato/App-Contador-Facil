import 'package:contador_facil/data/counting_repository.dart';
import 'package:contador_facil/data/database.dart';
import 'package:contador_facil/domain/counting_engine.dart';
import 'package:contador_facil/domain/models.dart';
import 'package:contador_facil/features/counting/counting_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Repositório que falha na próxima gravação, para testar a fila.
class _FlakyRepository extends CountingRepository {
  _FlakyRepository(super.db);
  bool failNext = false;

  @override
  Future<void> applyPlan(Session before, CommandPlan plan) {
    if (failNext) {
      failNext = false;
      throw StateError('disco cheio');
    }
    return super.applyPlan(before, plan);
  }
}

void main() {
  late AppDatabase db;
  late _FlakyRepository repo;
  late CountingEngine engine;
  late CountingController controller;
  var id = 0;

  final counter = Counter(
    id: 'c1',
    name: 'Portaria',
    createdAt: DateTime(2026, 12, 20),
    updatedAt: DateTime(2026, 12, 20),
  );

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = _FlakyRepository(db);
    engine = CountingEngine(newId: () => 'id${id++}', now: DateTime.now);
    await repo.upsertCounter(counter);
    controller = CountingController(
      counter: counter,
      repository: repo,
      engine: engine,
    );
    await controller.load();
  });

  tearDown(() async {
    controller.dispose();
    await db.close();
  });

  test('abre uma sessão ativa com saldo inicial', () {
    expect(controller.ready, isTrue);
    expect(controller.isActive, isTrue);
    expect(controller.balance, 0);
  });

  test('toques disparados juntos são gravados todos, em ordem (RN-06)', () async {
    final results = await Future.wait([
      for (var i = 0; i < 50; i++) controller.send(const Increment(1)),
    ]);
    expect(results.every((r) => r), isTrue);
    expect(controller.balance, 50);

    // O que está no banco é igual ao que a tela mostra.
    final (session, events) = await repo.openOrStart(counter, engine);
    expect(session.currentBalance, 50);
    final seqs = events.map((e) => e.seq).toList();
    expect(seqs, [...seqs]..sort());
    expect(seqs.toSet().length, seqs.length);
  });

  test('regra de negócio violada devolve false e mostra a mensagem', () async {
    final ok = await controller.send(const Decrement(1));
    expect(ok, isFalse);
    expect(controller.lastError, isNotNull);
    expect(controller.balance, 0);

    await controller.send(const Increment(1));
    expect(controller.lastError, isNull);
  });

  test('desfazer volta o saldo', () async {
    await controller.send(const Increment(3));
    await controller.send(const Undo());
    expect(controller.balance, 0);
  });

  test('pausa bloqueia toques e retomar libera', () async {
    await controller.send(const Pause());
    expect(controller.isPaused, isTrue);
    expect(await controller.send(const Increment(1)), isFalse);
    expect(controller.balance, 0);

    await controller.send(const Resume());
    expect(await controller.send(const Increment(1)), isTrue);
    expect(controller.balance, 1);
  });

  test('sessão encerrada não aceita toques; nova sessão recomeça (RN-04)',
      () async {
    await controller.send(const Increment(2));
    await controller.send(const EndSession());
    expect(controller.isEnded, isTrue);
    expect(await controller.send(const Increment(1)), isFalse);

    await controller.startNew();
    expect(controller.isActive, isTrue);
    expect(controller.balance, 0);
  });

  test('falha na gravação não muda a tela e não trava a fila', () async {
    await controller.send(const Increment(1));
    repo.failNext = true;

    final results = await Future.wait([
      controller.send(const Increment(1)), // falha ao gravar
      controller.send(const Increment(1)), // precisa continuar funcionando
    ]);
    expect(results, [false, true]);
    expect(controller.balance, 2);
    final (session, _) = await repo.openOrStart(counter, engine);
    expect(session.currentBalance, 2);
  });

  test('sessão alterada por fora é recarregada em vez de gravar por cima',
      () async {
    await controller.send(const Increment(1));

    // Outro "dispositivo" grava direto no banco.
    final (s, e) = await repo.openOrStart(counter, engine);
    await repo.applyPlan(s, engine.plan(s, e, const Increment(10)));

    final ok = await controller.send(const Increment(1));
    expect(ok, isFalse);
    expect(controller.balance, 11); // recarregou o que estava gravado

    expect(await controller.send(const Increment(1)), isTrue);
    expect(controller.balance, 12);
  });

  test('bloqueio de tela não afeta a contagem', () async {
    controller.toggleLock();
    expect(controller.locked, isTrue);
    controller.toggleLock();
    expect(controller.locked, isFalse);
  });

  test('descartar o controlador com comando pendente não lança erro', () async {
    final pending = controller.send(const Increment(1));
    controller.dispose();
    await pending;
    // O tearDown chama dispose de novo; recria para não duplicar.
    controller = CountingController(
      counter: counter,
      repository: repo,
      engine: engine,
    );
  });
}
