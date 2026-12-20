import 'ledger.dart';
import 'models.dart';

/// Exportação CSV da sessão (RF-11, RN-09, D-07).
abstract final class CsvExporter {
  static const separator = ';';
  static const lineBreak = '\r\n';
  static const bom = '\uFEFF';

  static const header = [
    'sessao_id',
    'contador',
    'seq',
    'data_hora',
    'tipo',
    'quantidade',
    'evento_revertido',
    'saldo',
    'observacao',
  ];

  static String exportSession({
    required Counter counter,
    required Session session,
    required List<CountEvent> events,
    required DateTime exportedAt,
    bool includeBom = true,
  }) {
    final list = Ledger.sorted(events);
    final running = Ledger.runningBalances(session.initialBalance, list);
    final finalBalance = Ledger.balance(session.initialBalance, list);
    final rows = <List<String>>[header];

    for (var i = 0; i < list.length; i++) {
      final e = list[i];
      rows.add([
        session.id,
        counter.name,
        '${e.seq}',
        formatLocal(e.at),
        e.type.code,
        e.type.isUndoable ? '${e.amount}' : '',
        e.revertsEventId ?? '',
        '${running[i]}',
        e.note ?? '',
      ]);
    }
    rows.add([
      session.id,
      counter.name,
      '',
      formatLocal(session.endedAt ?? exportedAt),
      'SALDO_FINAL',
      '',
      '',
      '$finalBalance',
      '',
    ]);

    final body = rows.map((r) => r.map(escape).join(separator)).join(lineBreak);
    return '${includeBom ? bom : ''}$body$lineBreak';
  }

  /// `aaaa-MM-dd HH:mm:ss` no fuso local do aparelho.
  static String formatLocal(DateTime t) {
    final l = t.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${l.year.toString().padLeft(4, '0')}-${two(l.month)}-${two(l.day)} '
        '${two(l.hour)}:${two(l.minute)}:${two(l.second)}';
  }

  /// Aspas quando necessário e proteção contra injeção de fórmula.
  static String escape(String value) {
    var v = value;
    if (v.isNotEmpty && '=+-@'.contains(v[0]) && int.tryParse(v) == null) {
      v = "'$v";
    }
    final needsQuotes = v.contains(separator) ||
        v.contains('"') ||
        v.contains('\n') ||
        v.contains('\r');
    if (needsQuotes) v = '"${v.replaceAll('"', '""')}"';
    return v;
  }
}
