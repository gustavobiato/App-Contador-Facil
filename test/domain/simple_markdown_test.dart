import 'dart:io';

import 'package:contador_facil/domain/simple_markdown.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('títulos, itens e parágrafos', () {
    final blocks = SimpleMarkdown.parse('''
# Título

Linha um
linha dois

## Seção

- item a
- item b
''');
    expect(blocks, [
      const TextBlock(BlockKind.h1, 'Título'),
      const TextBlock(BlockKind.paragraph, 'Linha um linha dois'),
      const TextBlock(BlockKind.h2, 'Seção'),
      const TextBlock(BlockKind.bullet, 'item a'),
      const TextBlock(BlockKind.bullet, 'item b'),
    ]);
  });

  test('texto vazio não gera blocos', () {
    expect(SimpleMarkdown.parse('\n\n  \n'), isEmpty);
  });

  group('política de privacidade (assets/politica_privacidade.md)', () {
    late List<TextBlock> blocks;
    late String raw;

    setUpAll(() {
      raw = File('assets/politica_privacidade.md').readAsStringSync();
      blocks = SimpleMarkdown.parse(raw);
    });

    test('tem um título e as seções exigidas pela seção 14', () {
      expect(blocks.where((b) => b.kind == BlockKind.h1), hasLength(1));
      final h2 = blocks.where((b) => b.kind == BlockKind.h2).map((b) => b.text);
      for (final needed in [
        'Dados que ficam no aparelho',
        'Publicidade',
        'Compras',
        'Permissões',
        'Seus direitos',
      ]) {
        expect(h2, contains(needed));
      }
    });

    test('promete só o que o app faz: sem cadastro e sem permissões sensíveis', () {
      expect(raw, contains('não pede nome'));
      expect(raw, contains('Google Play'));
      expect(raw, contains('não usa câmera, microfone, localização'));
    });
  });
}
