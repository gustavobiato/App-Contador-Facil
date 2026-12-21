import 'ledger.dart';
import 'models.dart';

/// Resumo da sessão (tela "Resumo da sessão", seção 7 da proposta).
class SessionSummary {
  const SessionSummary({
    required this.startedAt,
    required this.endedAt,
    required this.totalDuration,
    required this.activeDuration,
    required this.increments,
    required this.decrements,
    required this.incrementedTotal,
    required this.decrementedTotal,
    required this.corrections,
    required this.resets,
    required this.initialBalance,
    required this.finalBalance,
  });

  final DateTime startedAt;
  final DateTime? endedAt;

  /// Do início ao fim (ou até agora, se aberta).
  final Duration totalDuration;

  /// Descontando os períodos pausados.
  final Duration activeDuration;

  /// Toques válidos (não desfeitos).
  final int increments;
  final int decrements;
  final int incrementedTotal;
  final int decrementedTotal;

  /// Desfazer registrados (modo auditável).
  final int corrections;

  /// Zeramentos válidos.
  final int resets;
  final int initialBalance;
  final int finalBalance;

  factory SessionSummary.of(
    Session session,
    List<CountEvent> events, {
    required DateTime now,
  }) {
    final list = Ledger.sorted(events);
    final reverted = Ledger.revertedIds(list);
    var inc = 0, dec = 0, incTotal = 0, decTotal = 0, undos = 0, resets = 0;
    var paused = Duration.zero;
    DateTime? pausedAt;

    for (final e in list) {
      final valid = !reverted.contains(e.id);
      switch (e.type) {
        case EventType.increment when valid:
          inc++;
          incTotal += e.amount;
        case EventType.decrement when valid:
          dec++;
          decTotal += e.amount;
        case EventType.reset when valid:
          resets++;
        case EventType.undo:
          undos++;
        case EventType.sessionPause:
          pausedAt = e.at;
        case EventType.sessionResume:
          if (pausedAt != null) {
            paused += e.at.difference(pausedAt);
            pausedAt = null;
          }
        default:
          break;
      }
    }

    final end = session.endedAt ?? now;
    if (pausedAt != null) paused += end.difference(pausedAt);
    final total = end.difference(session.startedAt);
    final active = total - paused;

    return SessionSummary(
      startedAt: session.startedAt,
      endedAt: session.endedAt,
      totalDuration: total,
      activeDuration: active.isNegative ? Duration.zero : active,
      increments: inc,
      decrements: dec,
      incrementedTotal: incTotal,
      decrementedTotal: decTotal,
      corrections: undos,
      resets: resets,
      initialBalance: session.initialBalance,
      finalBalance: Ledger.balance(session.initialBalance, list),
    );
  }

  /// `1h 05min`, `12min 30s`, `45s`.
  static String formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}min';
    if (m > 0) return '${m}min ${s.toString().padLeft(2, '0')}s';
    return '${s}s';
  }
}
