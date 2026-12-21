import 'package:flutter/material.dart';

/// Pede o nome de um grupo. Devolve o nome já sem espaços nas pontas,
/// ou `null` se cancelado ou vazio.
Future<String?> askGroupName(BuildContext context, {String? initial}) async {
  final controller = TextEditingController(text: initial ?? '');
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(initial == null ? 'Novo grupo' : 'Renomear grupo'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Nome do grupo'),
          onChanged: (_) => setLocal(() {}),
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) Navigator.pop(ctx, v.trim());
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: controller.text.trim().isEmpty
                ? null
                : () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
  controller.dispose();
  return result;
}

Future<bool> confirmDeleteGroup(BuildContext context, String name, int counters) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Excluir o grupo "$name"?'),
      content: Text(counters == 0
          ? 'O grupo está vazio.'
          : 'Os $counters contadores do grupo não serão apagados: '
              'eles passam para "Sem grupo".'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Excluir grupo'),
        ),
      ],
    ),
  );
  return ok ?? false;
}
