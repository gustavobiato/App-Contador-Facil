import 'ledger.dart';
import 'models.dart';

/// Ações do usuário sobre uma sessão (RF-02, RF-05, RF-06, RF-08).
sealed class CountCommand {
  const CountCommand();
}

class Increment extends CountCommand {
  const Increment(this.amount);
  final int amount;
}

class Decrement extends CountCommand {
  const Decrement(this.amount);
  final int amount;
}

class Undo extends CountCommand {
  const Undo();
}

/// A confirmação reforçada (RF-08) é responsabilidade da interface;
/// o motor só aceita o comando já confirmado.
class Reset extends CountCommand {
  const Reset();
}

class Pause extends CountCommand {
  const Pause();
}

class Resume extends CountCommand {
  const Resume();
}

class EndSession extends CountCommand {
  const EndSession();
}

enum DomainErrorCode {
  sessionEnded,
  sessionPaused,
  sessionNotPaused,
  invalidAmount,
  negativeBalance,
  nothingToUndo,
  alreadyZero,
}

class DomainException implements Exception {
  const DomainException(this.code, this.message);
  final DomainErrorCode code;
  final String message;

  @override
  String toString() => 'DomainException(${code.name}): $message';
}

/// Resultado de um comando, a ser gravado numa única transação (RN-06).
class CommandPlan {
  const CommandPlan({
    required this.session,
    this.insert = const [],
    this.deleteEventIds = const [],
  });

  /// Sessão com status e saldo já atualizados.
  final Session session;
  final List<CountEvent> insert;

  /// Usado apenas no desfazer em modo não auditável (D-02).
  final List<String> deleteEventIds;
}

class NewSession {
  const NewSession(this.session, this.startEvent);
  final Session session;
  final CountEvent startEvent;
}

class CountingEngine {
  CountingEngine({
    required this.newId,
    required this.now,
    this.allowNegative = false,
  });

  final String Function() newId;
  final DateTime Function() now;

  /// D-06 / P-01.
  final bool allowNegative;

  NewSession startSession(Counter counter) {
    final sessionId = newId();
    final at = now();
    final session = Session(
      id: sessionId,
      counterId: counter.id,
      status: SessionStatus.active,
      startedAt: at,
      initialBalance: counter.initialValue,
      currentBalance: counter.initialValue,
      auditable: counter.auditable,
    );
    final start = CountEvent(
      id: newId(),
      sessionId: sessionId,
      seq: 1,
      type: EventType.sessionStart,
      at: at,
    );
    return NewSession(session, start);
  }

  /// [events] deve estar em ordem crescente de `seq` (como o repositório
  /// carrega). O saldo atual vem do cache da sessão (D-04); os testes garantem
  /// que ele coincide com [Ledger.balance].
  CommandPlan plan(
    Session session,
    List<CountEvent> events,
    CountCommand command,
  ) {
    assert(_isSorted(events), 'events fora de ordem de seq');
    if (session.status == SessionStatus.ended) {
      throw const DomainException(
        DomainErrorCode.sessionEnded,
        'Sessão encerrada não aceita novos eventos.',
      );
    }
    final current = session.currentBalance;
    final seq = events.isEmpty ? 1 : events.last.seq + 1;

    CountEvent event(EventType type, {int amount = 0, String? reverts}) =>
        CountEvent(
          id: newId(),
          sessionId: session.id,
          seq: seq,
          type: type,
          amount: amount,
          at: now(),
          revertsEventId: reverts,
        );

    return switch (command) {
      Increment(:final amount) => _count(
          session,
          current,
          amount,
          event,
          EventType.increment,
        ),
      Decrement(:final amount) => _count(
          session,
          current,
          amount,
          event,
          EventType.decrement,
        ),
      Undo() => _undo(session, current, events, event),
      Reset() => _reset(session, current, event),
      Pause() => _pause(session, current, event),
      Resume() => _resume(session, current, event),
      EndSession() => CommandPlan(
          session: session.copyWith(
            status: SessionStatus.ended,
            endedAt: now(),
            currentBalance: current,
          ),
          insert: [event(EventType.sessionEnd)],
        ),
    };
  }

  CommandPlan _count(
    Session session,
    int current,
    int amount,
    CountEvent Function(EventType, {int amount, String? reverts}) event,
    EventType type,
  ) {
    _requireActive(session);
    if (amount <= 0) {
      throw const DomainException(
        DomainErrorCode.invalidAmount,
        'A quantidade deve ser maior que zero.',
      );
    }
    final next =
        type == EventType.increment ? current + amount : current - amount;
    if (next < 0 && !allowNegative) {
      throw const DomainException(
        DomainErrorCode.negativeBalance,
        'O saldo não pode ficar negativo.',
      );
    }
    return CommandPlan(
      session: session.copyWith(currentBalance: next),
      insert: [event(type, amount: amount)],
    );
  }

  CommandPlan _undo(
    Session session,
    int current,
    List<CountEvent> events,
    CountEvent Function(EventType, {int amount, String? reverts}) event,
  ) {
    _requireActive(session);
    final target = Ledger.undoTargetInOrder(events);
    if (target == null) {
      throw const DomainException(
        DomainErrorCode.nothingToUndo,
        'Não há alteração para desfazer.',
      );
    }
    // Tudo depois do alvo já foi desfeito, então basta reverter o efeito dele.
    // RESET: o saldo estava em 0 e volta ao valor anterior registrado.
    final balance = switch (target.type) {
      EventType.increment => current - target.amount,
      EventType.decrement => current + target.amount,
      _ => current + target.amount,
    };
    final updated = session.copyWith(currentBalance: balance);
    if (session.auditable) {
      return CommandPlan(
        session: updated,
        insert: [event(EventType.undo, reverts: target.id)],
      );
    }
    return CommandPlan(session: updated, deleteEventIds: [target.id]);
  }

  CommandPlan _reset(
    Session session,
    int current,
    CountEvent Function(EventType, {int amount, String? reverts}) event,
  ) {
    _requireActive(session);
    if (current == 0) {
      throw const DomainException(
        DomainErrorCode.alreadyZero,
        'O saldo já está zerado.',
      );
    }
    return CommandPlan(
      session: session.copyWith(currentBalance: 0),
      insert: [event(EventType.reset, amount: current)],
    );
  }

  CommandPlan _pause(
    Session session,
    int current,
    CountEvent Function(EventType, {int amount, String? reverts}) event,
  ) {
    _requireActive(session);
    return CommandPlan(
      session: session.copyWith(
        status: SessionStatus.paused,
        currentBalance: current,
      ),
      insert: [event(EventType.sessionPause)],
    );
  }

  CommandPlan _resume(
    Session session,
    int current,
    CountEvent Function(EventType, {int amount, String? reverts}) event,
  ) {
    if (session.status != SessionStatus.paused) {
      throw const DomainException(
        DomainErrorCode.sessionNotPaused,
        'A sessão não está pausada.',
      );
    }
    return CommandPlan(
      session: session.copyWith(
        status: SessionStatus.active,
        currentBalance: current,
      ),
      insert: [event(EventType.sessionResume)],
    );
  }

  static bool _isSorted(List<CountEvent> events) {
    for (var i = 1; i < events.length; i++) {
      if (events[i].seq <= events[i - 1].seq) return false;
    }
    return true;
  }

  void _requireActive(Session session) {
    if (session.status == SessionStatus.paused) {
      throw const DomainException(
        DomainErrorCode.sessionPaused,
        'Retome a sessão para continuar contando.',
      );
    }
  }
}
