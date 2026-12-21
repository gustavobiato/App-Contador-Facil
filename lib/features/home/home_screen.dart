import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../domain/ad_policy.dart';
import '../../domain/grouping.dart';
import '../../domain/models.dart';
import '../ads/ad_slot.dart';
import '../counter_form/counter_form_sheet.dart';
import '../counting/counting_screen.dart';
import '../history/history_screen.dart';
import '../pro/pro_screen.dart';
import '../settings/settings_screen.dart';
import 'group_dialogs.dart';

/// Início: contadores por grupo e botão criar. O banner de anúncio só pode
/// aparecer aqui ou em configurações — nunca na contagem (RN-10).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counters = ref.watch(countersProvider);
    final groups = ref.watch(groupsProvider).valueOrNull ?? const <CounterGroup>[];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contador Fácil'),
        actions: [
          IconButton(
            tooltip: 'Novo grupo',
            icon: const Icon(Icons.create_new_folder_outlined),
            onPressed: () => _newGroup(context, ref),
          ),
          IconButton(
            tooltip: 'Configurações',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const SettingsScreen(),
            )),
          ),
        ],
      ),
      bottomNavigationBar: const AdSlot(surface: AdSurface.home),
      body: counters.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            const Center(child: Text('Não foi possível abrir os dados.')),
        data: (list) => list.isEmpty && groups.isEmpty
            ? const _EmptyState()
            : _Sections(sections: Grouping.sections(groups, list)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Novo contador'),
      ),
    );
  }

  Future<void> _newGroup(BuildContext context, WidgetRef ref) async {
    final name = await askGroupName(context);
    if (name == null) return;
    final now = DateTime.now();
    await ref.read(repositoryProvider).upsertGroup(CounterGroup(
          id: ref.read(idGeneratorProvider)(),
          name: name,
          createdAt: now,
          updatedAt: now,
        ));
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(repositoryProvider);
    final limits = ref.read(planLimitsProvider);
    if (!limits.canCreateCounter(await repo.countActiveCounters())) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('A versão grátis permite até 5 contadores ativos. '
            'Arquive um contador ou conheça o Pro.'),
        action: SnackBarAction(
          label: 'Conhecer o Pro',
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const ProScreen(),
          )),
        ),
      ));
      return;
    }
    if (!context.mounted) return;
    final counter = await showCounterForm(
      context,
      groups: ref.read(groupsProvider).valueOrNull ?? const [],
      newId: ref.read(idGeneratorProvider),
    );
    if (counter == null) return;
    await repo.upsertCounter(counter);
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CountingScreen(counter: counter),
    ));
  }
}

class _Sections extends ConsumerWidget {
  const _Sections({required this.sections});
  final List<CounterSection> sections;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasGroups = sections.any((s) => s.group != null);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
      children: [
        for (final s in sections) ...[
          if (s.group != null)
            _GroupHeader(group: s.group!, count: s.counters.length)
          else if (hasGroups)
            const _SimpleHeader('Sem grupo'),
          if (s.group != null && s.counters.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text('Nenhum contador neste grupo.'),
            ),
          for (final c in s.counters)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _CounterTile(counter: c),
            ),
        ],
      ],
    );
  }
}

class _SimpleHeader extends StatelessWidget {
  const _SimpleHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text(
          title,
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(color: Theme.of(context).colorScheme.primary),
        ),
      );
}

enum _GroupAction { rename, delete }

class _GroupHeader extends ConsumerWidget {
  const _GroupHeader({required this.group, required this.count});
  final CounterGroup group;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(repositoryProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 0, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              group.name,
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(color: Theme.of(context).colorScheme.primary),
            ),
          ),
          PopupMenuButton<_GroupAction>(
            tooltip: 'Opções do grupo ${group.name}',
            onSelected: (a) async {
              switch (a) {
                case _GroupAction.rename:
                  final name = await askGroupName(context, initial: group.name);
                  if (name == null) return;
                  await repo.upsertGroup(CounterGroup(
                    id: group.id,
                    name: name,
                    sortOrder: group.sortOrder,
                    createdAt: group.createdAt,
                    updatedAt: DateTime.now(),
                  ));
                case _GroupAction.delete:
                  if (await confirmDeleteGroup(context, group.name, count)) {
                    await repo.deleteGroup(group.id);
                  }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: _GroupAction.rename, child: Text('Renomear')),
              PopupMenuItem(value: _GroupAction.delete, child: Text('Excluir grupo')),
            ],
          ),
        ],
      ),
    );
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
      margin: EdgeInsets.zero,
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
          groups: ref.read(groupsProvider).valueOrNull ?? const [],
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
