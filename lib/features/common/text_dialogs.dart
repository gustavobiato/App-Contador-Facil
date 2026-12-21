import 'package:flutter/material.dart';

/// Diálogos com campo de texto. O campo pertence ao próprio diálogo (um
/// `State`): descartá-lo logo depois do `showDialog` quebra, porque a animação
/// de saída ainda desenha o campo ("used after being disposed").

/// Confirmação reforçada: o botão só habilita depois de digitar [word]
/// (ex.: ZERAR, APAGAR). Devolve `true` só se confirmado.
Future<bool> confirmByTyping(
  BuildContext context, {
  required String title,
  required String body,
  required String word,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => _TypeToConfirmDialog(
      title: title,
      body: body,
      word: word,
      confirmLabel: confirmLabel,
      destructive: destructive,
    ),
  );
  return ok ?? false;
}

class _TypeToConfirmDialog extends StatefulWidget {
  const _TypeToConfirmDialog({
    required this.title,
    required this.body,
    required this.word,
    required this.confirmLabel,
    required this.destructive,
  });

  final String title;
  final String body;
  final String word;
  final String confirmLabel;
  final bool destructive;

  @override
  State<_TypeToConfirmDialog> createState() => _TypeToConfirmDialogState();
}

class _TypeToConfirmDialogState extends State<_TypeToConfirmDialog> {
  final _controller = TextEditingController();

  bool get _matches =>
      _controller.text.trim().toUpperCase() == widget.word.toUpperCase();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.body),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: 'Digite ${widget.word}'),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: widget.destructive
              ? FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                )
              : null,
          onPressed: _matches ? () => Navigator.pop(context, true) : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Pede o nome de um grupo. Devolve o nome já sem espaços nas pontas,
/// ou `null` se cancelado ou vazio.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  String? initial,
  int maxLength = 40,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _AskTextDialog(
      title: title,
      label: label,
      initial: initial,
      maxLength: maxLength,
    ),
  );
}

class _AskTextDialog extends StatefulWidget {
  const _AskTextDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.maxLength,
  });

  final String title;
  final String label;
  final String? initial;
  final int maxLength;

  @override
  State<_AskTextDialog> createState() => _AskTextDialogState();
}

class _AskTextDialogState extends State<_AskTextDialog> {
  late final _controller = TextEditingController(text: widget.initial ?? '');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = _controller.text.trim();
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: widget.maxLength,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: widget.label),
        onChanged: (_) => setState(() {}),
        onSubmitted: (v) {
          if (v.trim().isNotEmpty) Navigator.pop(context, v.trim());
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: value.isEmpty ? null : () => Navigator.pop(context, value),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
