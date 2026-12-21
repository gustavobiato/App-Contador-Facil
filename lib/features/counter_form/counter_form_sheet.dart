import 'package:flutter/material.dart';

import '../../domain/models.dart';

/// Cores com nome (seção 7.1). Todas passam de 4,5:1 com a letra branca do avatar.
const counterColors = <(int, String)>[
  (0xFF00796B, 'Verde-azulado'),
  (0xFF1565C0, 'Azul'),
  (0xFF7B1FA2, 'Roxo'),
  (0xFFBF360C, 'Laranja'),
  (0xFFC62828, 'Vermelho'),
  (0xFF2E7D32, 'Verde'),
  (0xFF6D4C41, 'Marrom'),
  (0xFF546E7A, 'Cinza'),
];

/// Criar ou editar contador (RF-01, RF-03, RF-09).
/// Devolve o contador pronto para gravar, ou `null` se cancelado.
Future<Counter?> showCounterForm(
  BuildContext context, {
  Counter? existing,
  List<CounterGroup> groups = const [],
  required String Function() newId,
}) =>
    showModalBottomSheet<Counter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          _CounterForm(existing: existing, groups: groups, newId: newId),
    );

class _CounterForm extends StatefulWidget {
  const _CounterForm({
    required this.existing,
    required this.groups,
    required this.newId,
  });
  final Counter? existing;
  final List<CounterGroup> groups;
  final String Function() newId;

  @override
  State<_CounterForm> createState() => _CounterFormState();
}

class _CounterFormState extends State<_CounterForm> {
  late final TextEditingController _name;
  late final TextEditingController _initial;
  late final TextEditingController _customStep;
  late int _step;
  late int _color;
  late bool _auditable;
  late bool _sound;
  late bool _vibration;
  String? _groupId;

  static const _presetSteps = [1, 2, 5, 10];

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    _name = TextEditingController(text: c?.name ?? '');
    _initial = TextEditingController(text: '${c?.initialValue ?? 0}');
    _step = c?.step ?? 1;
    _customStep = TextEditingController(
      text: _presetSteps.contains(_step) ? '' : '$_step',
    );
    _color = c?.colorValue ?? counterColors.first.$1;
    _auditable = c?.auditable ?? true;
    _sound = c?.soundEnabled ?? false;
    _vibration = c?.vibrationEnabled ?? true;
    final gid = c?.groupId;
    _groupId = widget.groups.any((g) => g.id == gid) ? gid : null;
  }

  @override
  void dispose() {
    _name.dispose();
    _initial.dispose();
    _customStep.dispose();
    super.dispose();
  }

  int? get _initialValue => int.tryParse(_initial.text.trim());

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      _initialValue != null &&
      _initialValue! >= 0 &&
      _step > 0 &&
      _step <= 1000000;

  void _save() {
    if (!_valid) return;
    final now = DateTime.now();
    final base = widget.existing ??
        Counter(id: widget.newId(), name: '', createdAt: now, updatedAt: now);
    Navigator.pop(
      context,
      base.copyWith(
        name: _name.text.trim(),
        step: _step,
        initialValue: _initialValue,
        colorValue: _color,
        groupId: _groupId,
        clearGroup: _groupId == null,
        auditable: _auditable,
        soundEnabled: _sound,
        vibrationEnabled: _vibration,
        updatedAt: now,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_editing ? 'Editar contador' : 'Novo contador',
                style: text.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: !_editing,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nome *'),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: _initial,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Valor inicial',
                helperText: _editing ? 'Vale a partir da próxima sessão' : null,
                errorText: _initialValue == null || _initialValue! < 0
                    ? 'Informe um número inteiro a partir de 0'
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (widget.groups.isNotEmpty) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                initialValue: _groupId,
                decoration: const InputDecoration(labelText: 'Grupo'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Sem grupo'),
                  ),
                  for (final g in widget.groups)
                    DropdownMenuItem<String?>(value: g.id, child: Text(g.name)),
                ],
                onChanged: (v) => setState(() => _groupId = v),
              ),
            ],
            const SizedBox(height: 20),
            Text('Incremento', style: text.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final v in _presetSteps)
                  ChoiceChip(
                    label: Text('$v'),
                    selected: _step == v && _customStep.text.isEmpty,
                    onSelected: (_) => setState(() {
                      _step = v;
                      _customStep.clear();
                    }),
                  ),
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: _customStep,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Outro',
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() {
                      final parsed = int.tryParse(v.trim());
                      _step = parsed ?? (v.trim().isEmpty ? 1 : 0);
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Cor', style: text.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (value, label) in counterColors)
                  ChoiceChip(
                    avatar: CircleAvatar(backgroundColor: Color(value)),
                    label: Text(label),
                    selected: _color == value,
                    onSelected: (_) => setState(() => _color = value),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Modo auditável'),
              subtitle: Text(_editing
                  ? 'Registra cada correção. Vale a partir da próxima sessão.'
                  : 'Registra cada correção com data e hora'),
              value: _auditable,
              onChanged: (v) => setState(() => _auditable = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Vibrar a cada toque'),
              value: _vibration,
              onChanged: (v) => setState(() => _vibration = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Som a cada toque'),
              subtitle: const Text('Usa o som de toque do sistema'),
              value: _sound,
              onChanged: (v) => setState(() => _sound = v),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _valid ? _save : null,
              child: Text(_editing ? 'Salvar' : 'Criar e começar'),
            ),
          ],
        ),
      ),
    );
  }
}
