import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../history/history_screen.dart';

/// Contadores arquivados: consultar histórico ou reativar (RF-01).
class ArchivedCountersScreen extends ConsumerWidget {
  const ArchivedCountersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final archived = ref.watch(archivedCountersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Arquivados')),
      body: archived.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => const Center(child: Text('Não foi possível carregar.')),
        data: (list) => list.isEmpty
            ? const Center(child: Text('Nenhum contador arquivado.'))
            : ListView(
                children: [
                  for (final c in list)
                    ListTile(
                      leading: CircleAvatar(backgroundColor: Color(c.colorValue)),
                      title: Text(c.name),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => HistoryScreen(counter: c),
                        ),
                      ),
                      trailing: TextButton(
                        child: const Text('Reativar'),
                        onPressed: () async {
                          final repo = ref.read(repositoryProvider);
                          final limits = ref.read(planLimitsProvider);
                          final messenger = ScaffoldMessenger.of(context);
                          if (!limits.canCreateCounter(
                              await repo.countActiveCounters())) {
                            messenger.showSnackBar(const SnackBar(
                              content: Text('Limite de 5 contadores ativos na '
                                  'versão grátis. Arquive outro antes.'),
                            ));
                            return;
                          }
                          await repo.setArchived(c, archived: false);
                        },
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
