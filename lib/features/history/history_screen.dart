import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../domain/csv_exporter.dart';
import '../../domain/models.dart';
import 'session_detail_screen.dart';

/// Histórico de sessões de um contador (tela "Histórico", seção 7).
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key, required this.counter});
  final Counter counter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsProvider(counter.id));
    final limits = ref.watch(planLimitsProvider);
    return Scaffold(
      appBar: AppBar(title: Text('Histórico · ${counter.name}')),
      body: sessions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            const Center(child: Text('Não foi possível abrir o histórico.')),
        data: (all) {
          if (all.isEmpty) {
            return const Center(child: Text('Nenhuma sessão ainda.'));
          }
          final visible = limits.visibleSessions(all);
          final hidden = all.length - visible.length;
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final s in visible) _SessionTile(counter: counter, session: s),
              if (hidden > 0)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    '$hidden sessões mais antigas estão guardadas e aparecem na '
                    'versão Pro. Elas continuam no backup.',
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.counter, required this.session});
  final Counter counter;
  final Session session;

  @override
  Widget build(BuildContext context) {
    final (icon, status) = switch (session.status) {
      SessionStatus.active => (Icons.fiber_manual_record, 'Em andamento'),
      SessionStatus.paused => (Icons.pause_circle_outline, 'Pausada'),
      SessionStatus.ended => (Icons.check_circle_outline, 'Encerrada'),
    };
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(CsvExporter.formatLocal(session.startedAt)),
        subtitle: Text(status),
        trailing: Text(
          '${session.currentBalance}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) =>
              SessionDetailScreen(counter: counter, sessionId: session.id),
        )),
      ),
    );
  }
}
