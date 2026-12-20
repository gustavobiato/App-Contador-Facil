import 'models.dart';

/// Cálculos de saldo a partir dos eventos de uma sessão (RN-01, RN-02, RN-03).
abstract final class Ledger {
  static List<CountEvent> sorted(Iterable<CountEvent> events) =>
      events.toList()..sort((a, b) => a.seq.compareTo(b.seq));

  /// IDs de eventos revertidos por um UNDO.
  static Set<String> revertedIds(Iterable<CountEvent> events) => {
        for (final e in events)
          if (e.type == EventType.undo && e.revertsEventId != null)
            e.revertsEventId!,
      };

  /// Saldo final: inicial + incrementos − decrementos válidos; RESET zera.
  static int balance(int initial, Iterable<CountEvent> events) {
    final reverted = revertedIds(events);
    var b = initial;
    for (final e in sorted(events)) {
      if (reverted.contains(e.id)) continue;
      switch (e.type) {
        case EventType.increment:
          b += e.amount;
        case EventType.decrement:
          b -= e.amount;
        case EventType.reset:
          b = 0;
        default:
          break;
      }
    }
    return b;
  }

  /// Saldo após cada evento, como foi visto em tela no momento (para CSV).
  /// O último valor sempre coincide com [balance].
  static List<int> runningBalances(int initial, Iterable<CountEvent> events) {
    final list = sorted(events);
    final byId = {for (final e in list) e.id: e};
    var b = initial;
    final out = <int>[];
    for (final e in list) {
      switch (e.type) {
        case EventType.increment:
          b += e.amount;
        case EventType.decrement:
          b -= e.amount;
        case EventType.reset:
          b = 0;
        case EventType.undo:
          final target = byId[e.revertsEventId];
          if (target != null) {
            switch (target.type) {
              case EventType.increment:
                b -= target.amount;
              case EventType.decrement:
                b += target.amount;
              case EventType.reset:
                b += target.amount;
              default:
                break;
            }
          }
        default:
          break;
      }
      out.add(b);
    }
    return out;
  }

  /// Último evento que altera saldo e ainda não foi desfeito (RF-05).
  static CountEvent? undoTarget(Iterable<CountEvent> events) =>
      undoTargetInOrder(sorted(events));

  /// Igual a [undoTarget], para lista já ordenada por `seq` (sem reordenar).
  static CountEvent? undoTargetInOrder(List<CountEvent> events) {
    final reverted = <String>{};
    for (var i = events.length - 1; i >= 0; i--) {
      final e = events[i];
      if (e.type == EventType.undo && e.revertsEventId != null) {
        reverted.add(e.revertsEventId!);
      } else if (e.type.isUndoable && !reverted.contains(e.id)) {
        return e;
      }
    }
    return null;
  }

  static int nextSeq(Iterable<CountEvent> events) {
    var max = 0;
    for (final e in events) {
      if (e.seq > max) max = e.seq;
    }
    return max + 1;
  }
}
