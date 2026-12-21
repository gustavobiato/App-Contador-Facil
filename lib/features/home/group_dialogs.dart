import 'package:flutter/material.dart';

import '../common/text_dialogs.dart';

/// Pede o nome de um grupo. Devolve o nome já sem espaços nas pontas,
/// ou `null` se cancelado ou vazio.
Future<String?> askGroupName(BuildContext context, {String? initial}) =>
    askText(
      context,
      title: initial == null ? 'Novo grupo' : 'Renomear grupo',
      label: 'Nome do grupo',
      initial: initial,
    );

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
