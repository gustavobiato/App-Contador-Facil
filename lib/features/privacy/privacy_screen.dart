import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../domain/simple_markdown.dart';

/// Política de privacidade dentro do app (seção 14 da proposta).
/// O texto vem de `assets/politica_privacidade.md`.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Política de privacidade')),
      body: FutureBuilder<String>(
        future: rootBundle.loadString('assets/politica_privacidade.md'),
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Não foi possível abrir o texto.'));
          }
          final text = snap.data;
          if (text == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final styles = Theme.of(context).textTheme;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              for (final b in SimpleMarkdown.parse(text))
                switch (b.kind) {
                  BlockKind.h1 => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(b.text, style: styles.headlineSmall),
                    ),
                  BlockKind.h2 => Padding(
                      padding: const EdgeInsets.only(top: 20, bottom: 6),
                      child: Text(b.text, style: styles.titleMedium),
                    ),
                  BlockKind.paragraph => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(b.text, style: styles.bodyMedium),
                    ),
                  BlockKind.bullet => Padding(
                      padding: const EdgeInsets.only(left: 8, bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('•  '),
                          Expanded(child: Text(b.text, style: styles.bodyMedium)),
                        ],
                      ),
                    ),
                },
            ],
          );
        },
      ),
    );
  }
}
