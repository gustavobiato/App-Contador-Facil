import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/sharing.dart';
import '../../domain/csv_exporter.dart';
import '../../domain/ledger.dart';
import '../../domain/models.dart';
import '../../domain/session_summary.dart';

/// Resumo da sessão + lista de eventos + exportação CSV (RF-07, RF-11).
class SessionDetailScreen extends ConsumerStatefulWidget {
  const SessionDetailScreen({
    super.key,
    required this.counter,
    required this.sessionId,
  });

  final Counter counter;
  final String sessionId;

  @override
  ConsumerState<SessionDetailScreen> createState() =>
      _SessionDetailScreenState();
}

class _SessionDetailScreenState extends ConsumerState<SessionDetailScreen> {
  late final Future<(Session, List<CountEvent>)> _data = _load();

  Future<(Session, List<CountEvent>)> _load() async {
    final repo = ref.read(repositoryProvider);
    final session = await repo.session(widget.sessionId);
    final events = await repo.events(widget.sessionId);
    return (session, events);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(Session, List<CountEvent>)>(
      future: _data,
      builder: (context, snap) {
        final data = snap.data;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Resumo da sessão'),
            actions: [
              if (data != null)
                IconButton(
                  tooltip: 'Exportar CSV',
                  icon: const Icon(Icons.ios_share),
                  onPressed: () => Sharing.shareSessionCsv(
                    counter: widget.counter,
                    session: data.$1,
                    events: data.$2,
                  ),
                ),
            ],
          ),
          body: snap.hasError
              ? const Center(child: Text('Não foi possível abrir a sessão.'))
              : data == null
                  ? const Center(child: CircularProgressIndicator())
                  : _Body(session: data.$1, events: data.$2),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.session, required this.events});
  final Session session;
  final List<CountEvent> events;

  @override
  Widget build(BuildContext context) {
    final s = SessionSummary.of(session, events, now: DateTime.now());
    final list = Ledger.sorted(events);
    final running = Ledger.runningBalances(session.initialBalance, list);
    final reverted = Ledger.revertedIds(list);
    final text = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: Semantics(
            label: 'Saldo final ${s.finalBalance}',
            child: Text('${s.finalBalance}', style: text.displayMedium),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _Row('Início', CsvExporter.formatLocal(s.startedAt)),
                _Row('Fim', s.endedAt == null
                    ? 'Em andamento'
                    : CsvExporter.formatLocal(s.endedAt!)),
                _Row('Duração', SessionSummary.formatDuration(s.totalDuration)),
                _Row('Tempo contando',
                    SessionSummary.formatDuration(s.activeDuration)),
                const Divider(),
                _Row('Saldo inicial', '${s.initialBalance}'),
                _Row('Incrementos', '${s.increments} (+${s.incrementedTotal})'),
                _Row('Decrementos', '${s.decrements} (−${s.decrementedTotal})'),
                _Row('Correções', '${s.corrections}'),
                _Row('Zeramentos', '${s.resets}'),
                _Row('Saldo final', '${s.finalBalance}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('Eventos', style: text.titleMedium),
        const SizedBox(height: 8),
        if (!session.auditable)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Modo não auditável: toques desfeitos não aparecem.'),
          ),
        for (var i = list.length - 1; i >= 0; i--)
          _EventTile(
            event: list[i],
            balanceAfter: running[i],
            reverted: reverted.contains(list[i].id),
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

class _EventTile extends StatelessWidget {
  const _EventTile({
    required this.event,
    required this.balanceAfter,
    required this.reverted,
  });

  final CountEvent event;
  final int balanceAfter;
  final bool reverted;

  @override
  Widget build(BuildContext context) {
    final (icon, label) = switch (event.type) {
      EventType.increment => (Icons.add, '+${event.amount}'),
      EventType.decrement => (Icons.remove, '−${event.amount}'),
      EventType.undo => (Icons.undo, 'Desfazer'),
      EventType.reset => (Icons.restart_alt, 'Zerado (era ${event.amount})'),
      EventType.sessionStart => (Icons.play_arrow, 'Início'),
      EventType.sessionPause => (Icons.pause, 'Pausa'),
      EventType.sessionResume => (Icons.play_arrow, 'Retomada'),
      EventType.sessionEnd => (Icons.stop, 'Encerramento'),
    };
    return ListTile(
      dense: true,
      leading: Icon(icon),
      title: Text(
        reverted ? '$label (desfeito)' : label,
        style: reverted
            ? const TextStyle(decoration: TextDecoration.lineThrough)
            : null,
      ),
      subtitle: Text(CsvExporter.formatLocal(event.at)),
      trailing: Text('$balanceAfter'),
    );
  }
}
