/// Leitor mínimo de Markdown para a política de privacidade: títulos (`#`,
/// `##`), itens (`- `) e parágrafos. Linhas seguidas viram um só parágrafo.
enum BlockKind { h1, h2, paragraph, bullet }

class TextBlock {
  const TextBlock(this.kind, this.text);
  final BlockKind kind;
  final String text;

  @override
  bool operator ==(Object other) =>
      other is TextBlock && other.kind == kind && other.text == text;

  @override
  int get hashCode => Object.hash(kind, text);

  @override
  String toString() => 'TextBlock($kind, $text)';
}

abstract final class SimpleMarkdown {
  static List<TextBlock> parse(String source) {
    final blocks = <TextBlock>[];
    final paragraph = <String>[];

    void flush() {
      if (paragraph.isEmpty) return;
      blocks.add(TextBlock(BlockKind.paragraph, paragraph.join(' ')));
      paragraph.clear();
    }

    for (final raw in source.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) {
        flush();
      } else if (line.startsWith('## ')) {
        flush();
        blocks.add(TextBlock(BlockKind.h2, line.substring(3).trim()));
      } else if (line.startsWith('# ')) {
        flush();
        blocks.add(TextBlock(BlockKind.h1, line.substring(2).trim()));
      } else if (line.startsWith('- ')) {
        flush();
        blocks.add(TextBlock(BlockKind.bullet, line.substring(2).trim()));
      } else {
        paragraph.add(line);
      }
    }
    flush();
    return blocks;
  }
}
