import 'package:contador_facil/domain/counting_engine.dart';
import 'package:contador_facil/domain/ledger.dart';
import 'package:contador_facil/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Matcher throwsDomain(DomainErrorCode code) => throwsA(
      isA<DomainException>().having((e) => e.code, 'code', code),
    );

void main() {
  group('RN-01 / RN-02 saldo', () {
    test('começa em zero', () {
      final h = Harness();
      expect(h.session.currentBalance, 0);
      expect(h.events.single.type, EventType.sessionStart);
    });

    test('começa no valor inicial explícito', () {
      final h = Harness(initialValue: 40);
      h.run(const Increment(2));
      expect(h.session.currentBalance, 42);
    });

    test('incrementos e decrementos com passo configurável (RF-03)', () {
      final h = Harness();
      h.run(const Increment(5));
      h.run(const Increment(5));
      h.run(const Decrement(2));
      expect(h.session.currentBalance, 8);
      expect(Ledger.balance(0, h.events), 8);
    });

    test('um evento por comando (RF-02)', () {
      final h = Harness();
      final plan = h.run(const Increment(1));
      expect(plan.insert, hasLength(1));
      expect(plan.insert.single.seq, 2);
    });

    test('bloqueia saldo negativo por padrão (D-06)', () {
      final h = Harness();
      expect(() => h.run(const Decrement(1)),
          throwsDomain(DomainErrorCode.negativeBalance));
    });

    test('permite negativo quando configurado', () {
      final h = Harness(allowNegative: true);
      h.run(const Decrement(3));
      expect(h.session.currentBalance, -3);
    });

    test('quantidade inválida', () {
      final h = Harness();
      expect(() => h.run(const Increment(0)),
          throwsDomain(DomainErrorCode.invalidAmount));
    });
  });

  group('RN-03 desfazer', () {
    test('auditável: cria UNDO vinculado e mantém o evento original', () {
      final h = Harness();
      h.run(const Increment(1));
      h.run(const Increment(1));
      final target = h.events.last;
      h.run(const Undo());
      expect(h.session.currentBalance, 1);
      expect(h.events.last.type, EventType.undo);
      expect(h.events.last.revertsEventId, target.id);
      expect(h.events.where((e) => e.id == target.id), hasLength(1));
    });

    test('auditável: desfazer em sequência volta evento a evento', () {
      final h = Harness();
      h.run(const Increment(1));
      h.run(const Increment(10));
      h.run(const Undo());
      h.run(const Undo());
      expect(h.session.currentBalance, 0);
      expect(() => h.run(const Undo()),
          throwsDomain(DomainErrorCode.nothingToUndo));
    });

    test('não auditável: apaga o evento desfeito', () {
      final h = Harness(auditable: false);
      h.run(const Increment(1));
      final plan = h.run(const Undo());
      expect(plan.insert, isEmpty);
      expect(plan.deleteEventIds, hasLength(1));
      expect(h.session.currentBalance, 0);
      expect(h.events.single.type, EventType.sessionStart);
    });

    test('desfazer zeramento restaura saldo anterior', () {
      final h = Harness();
      h.run(const Increment(7));
      h.run(const Reset());
      expect(h.session.currentBalance, 0);
      h.run(const Undo());
      expect(h.session.currentBalance, 7);
    });
  });

  group('RN-05 zerar', () {
    test('registra o saldo anterior', () {
      final h = Harness();
      h.run(const Increment(12));
      h.run(const Reset());
      expect(h.events.last.type, EventType.reset);
      expect(h.events.last.amount, 12);
    });

    test('não zera o que já está zerado', () {
      final h = Harness();
      expect(() => h.run(const Reset()),
          throwsDomain(DomainErrorCode.alreadyZero));
    });
  });

  group('RF-06 / RN-04 sessão', () {
    test('pausada não conta; retomada volta a contar', () {
      final h = Harness();
      h.run(const Increment(1));
      h.run(const Pause());
      expect(h.session.status, SessionStatus.paused);
      expect(() => h.run(const Increment(1)),
          throwsDomain(DomainErrorCode.sessionPaused));
      h.run(const Resume());
      h.run(const Increment(1));
      expect(h.session.currentBalance, 2);
    });

    test('retomar sessão não pausada é erro', () {
      final h = Harness();
      expect(() => h.run(const Resume()),
          throwsDomain(DomainErrorCode.sessionNotPaused));
    });

    test('encerrada não aceita eventos', () {
      final h = Harness();
      h.run(const Increment(3));
      h.run(const EndSession());
      expect(h.session.status, SessionStatus.ended);
      expect(h.session.endedAt, isNotNull);
      expect(h.session.currentBalance, 3);
      for (final cmd in const <CountCommand>[
        Increment(1),
        Undo(),
        Reset(),
        Resume(),
        EndSession(),
      ]) {
        expect(() => h.run(cmd), throwsDomain(DomainErrorCode.sessionEnded));
      }
    });

    test('pausa e retomada não são desfeitas', () {
      final h = Harness();
      h.run(const Increment(2));
      h.run(const Pause());
      h.run(const Resume());
      h.run(const Undo());
      expect(h.session.currentBalance, 0);
    });
  });

  test('seq é único e crescente', () {
    final h = Harness();
    for (var i = 0; i < 50; i++) {
      h.run(const Increment(1));
    }
    final seqs = h.events.map((e) => e.seq).toList();
    expect(seqs.toSet(), hasLength(seqs.length));
    expect(seqs, orderedEquals([...seqs]..sort()));
  });

  test('10 mil eventos: cache, saldo e saldo corrido coincidem', () {
    final h = Harness();
    for (var i = 0; i < 10000; i++) {
      switch (i % 7) {
        case 5:
          h.run(const Undo());
        case 6:
          h.run(const Decrement(1));
        default:
          h.run(const Increment(1));
      }
    }
    final balance = Ledger.balance(0, h.events);
    expect(h.session.currentBalance, balance);
    expect(Ledger.runningBalances(0, h.events).last, balance);
  });
}
