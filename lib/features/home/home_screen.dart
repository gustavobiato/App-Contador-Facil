import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../domain/models.dart';
import '../counter_form/counter_form_sheet.dart';
import '../counting/counting_screen.dart';
import '../history/history_screen.dart';
import '../settings/settings_screen.dart';

/// Início: contadores recentes e botão criar. Banner de anúncio (etapa 5)
/// só pode aparecer aqui ou em configurações — nunca na contagem (RN-10).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counters = ref.watch(countersProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contador Fácil'),
        actions: [
          IconButton(
            tooltip: 'Configurações',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const SettingsScreen(),
            )),
          ),
        ],
      ),
      body: counters.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            const Center(child: Text('Não foi possível abrir os dados.')),
        data: (list) => list.isEmpty
            ? const _EmptyState()
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) => _CounterTile(counter: list[i]),
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Novo contador'),
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(repositoryProvider);
    final limits = ref.read(planLimitsProvider);
    if (!limits.canCreateCounter(await repo.countActiveCounters())) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('A versão grátis permite até 5 contadores ativos. '
            'Arquive um contador ou conheça o Pro.'),
      ));
      return;
    }
    if (!context.mounted) return;
    final counter =
        await showCounterForm(context, newId: ref.read(idGeneratorProvider));
    if (counter == null) return;
    await repo.upsertCounter(counter);
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CountingScreen(counter: counter),
    ));
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Conte, corrija e exporte.',
                style: text.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            const _Benefit(Icons.block, 'Sem anúncios durante a contagem'),
            const _Benefit(Icons.undo, 'Desfaça erros sem perder o resto'),
            const _Benefit(Icons.history, 'Cada toque pode ficar registrado'),
            const _Benefit(Icons.cloud_off, 'Funciona offline e sem cadastro'),
            const SizedBox(height: 24),
            Text('Toque em "Novo contador" para começar.',
                style: text.bodyMedium, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 10),
            Flexible(child: Text(text)),
          ],
        ),
      );
}

enum _Action { edit, history, archive, delete }

class _CounterTile extends ConsumerWidget {
  const _CounterTile({required this.counter});
  final Counter counter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Color(counter.colorValue),
          child: Text(
            counter.name.characters.first.toUpperCase(),
            style: const TextStyle(color: Colors.white),
          ),
        ),
        title: Text(counter.name),
        subtitle: Text('Passo ${counter.step}'
            '${counter.auditable ? ' · auditável' : ''}'),
        trailing: PopupMenuButton<_Action>(
          tooltip: 'Opções',
          onSelected: (a) => _onAction(context, ref, a),
          itemBuilder: (_) => const [
            PopupMenuItem(value: _Action.edit, child: Text('Editar')),
            PopupMenuItem(value: _Action.history, child: Text('Histórico')),
            PopupMenuItem(value: _Action.archive, child: Text('Arquivar')),
            PopupMenuItem(value: _Action.delete, child: Text('Excluir')),
          ],
        ),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => CountingScreen(counter: counter),
        )),
      ),
    );
  }

  Future<void> _onAction(BuildContext context, WidgetRef ref, _Action a) async {
    final repo = ref.read(repositoryProvider);
    switch (a) {
      case _Action.edit:
        final edited = await showCounterForm(
          context,
          existing: counter,
          newId: ref.read(idGeneratorProvider),
        );
        if (edited != null) await repo.upsertCounter(edited);
      case _Action.history:
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => HistoryScreen(counter: counter),
        ));
      case _Action.archive:
        await repo.setArchived(counter, archived: true);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('"${counter.name}" arquivado.'),
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () => repo.setArchived(counter, archived: false),
          ),
        ));
      case _Action.delete:
        await _delete(context, ref);
    }
  }

  /// RN-08: exclusão com histórico exige confirmação e avisa que é permanente.
  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(repositoryProvider);
    final hasHistory = await repo.counterHasHistory(counter.id);
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Excluir "${counter.name}"?'),
        content: Text(hasHistory
            ? 'O contador e todo o histórico serão apagados. '
                'Esta ação é permanente. Exporte o CSV antes, se precisar.'
            : 'Esta ação é permanente.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok == true) await repo.deleteCounter(counter.id);
  }
}
