import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../domain/models.dart';
import '../counting/counting_screen.dart';

/// Início: contadores recentes e botão criar. Banner de anúncio (etapa 5)
/// só pode aparecer aqui ou em configurações — nunca na contagem (RN-10).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counters = ref.watch(countersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Contador Fácil')),
      body: counters.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => const Center(child: Text('Não foi possível abrir os dados.')),
        data: (list) => list.isEmpty
            ? const _EmptyState()
            : ListView.separated(
                padding: const EdgeInsets.all(12),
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
    final counter = await showModalBottomSheet<Counter>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CounterForm(newId: ref.read(idGeneratorProvider)),
    );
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
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Text(
          'Conte, corrija e exporte.\n\nCrie seu primeiro contador para começar.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _CounterTile extends ConsumerWidget {
  const _CounterTile({required this.counter});
  final Counter counter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(backgroundColor: Color(counter.colorValue)),
        title: Text(counter.name),
        subtitle: Text('Passo ${counter.step}'
            '${counter.auditable ? ' · auditável' : ''}'),
        trailing: PopupMenuButton<String>(
          onSelected: (v) => v == 'delete' ? _delete(context, ref) : null,
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'delete', child: Text('Excluir')),
          ],
        ),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => CountingScreen(counter: counter),
        )),
      ),
    );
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
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok == true) await repo.deleteCounter(counter.id);
  }
}

/// Formulário mínimo de criação (RF-01, RF-03). Cor/som/vibração: etapa 3.
class _CounterForm extends StatefulWidget {
  const _CounterForm({required this.newId});
  final String Function() newId;

  @override
  State<_CounterForm> createState() => _CounterFormState();
}

class _CounterFormState extends State<_CounterForm> {
  final _name = TextEditingController();
  final _initial = TextEditingController(text: '0');
  int _step = 1;
  bool _auditable = true;

  @override
  void dispose() {
    _name.dispose();
    _initial.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final now = DateTime.now();
    Navigator.pop(
      context,
      Counter(
        id: widget.newId(),
        name: name,
        step: _step,
        initialValue: int.tryParse(_initial.text) ?? 0,
        auditable: _auditable,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Novo contador', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: 60,
            decoration: const InputDecoration(labelText: 'Nome *'),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: _initial,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Valor inicial'),
          ),
          const SizedBox(height: 16),
          const Text('Incremento'),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 1, label: Text('1')),
              ButtonSegment(value: 2, label: Text('2')),
              ButtonSegment(value: 5, label: Text('5')),
              ButtonSegment(value: 10, label: Text('10')),
            ],
            selected: {_step},
            onSelectionChanged: (s) => setState(() => _step = s.first),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Modo auditável'),
            subtitle: const Text('Registra cada correção com data e hora'),
            value: _auditable,
            onChanged: (v) => setState(() => _auditable = v),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _name.text.trim().isEmpty ? null : _save,
            child: const Text('Criar e começar'),
          ),
        ],
      ),
    );
  }
}
