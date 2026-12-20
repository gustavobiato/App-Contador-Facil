import 'package:contador_facil/domain/counting_engine.dart';
import 'package:contador_facil/domain/csv_exporter.dart';
import 'package:contador_facil/domain/ledger.dart';
import 'package:contador_facil/domain/plan_limits.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  group('Ledger', () {
    test('saldo corrido reflete o que foi visto em tela', () {
      final h = Harness();
      h.run(const Increment(1)); // 1
      h.run(const Increment(1)); // 2
      h.run(const Undo()); // 1
      h.run(const Increment(5)); // 6
      h.run(const Reset()); // 0
      h.run(const Undo()); // 6
      expect(Ledger.runningBalances(0, h.events), [0, 1, 2, 1, 6, 0, 6]);
      expect(Ledger.balance(0, h.events), 6);
    });
  });

  group('CSV (RF-11 / RN-09)', () {
    test('cabeçalho, eventos, saldo final e BOM', () {
      final h = Harness();
      h.run(const Increment(2));
      h.run(const Undo());
      h.run(const Increment(3));
      h.run(const EndSession());

      final csv = CsvExporter.exportSession(
        counter: h.counter,
        session: h.session,
        events: h.events,
        exportedAt: DateTime(2026, 12, 20, 9),
      );
      expect(csv.startsWith('\uFEFF'), isTrue);
      final lines = csv.substring(1).trimRight().split('\r\n');
      expect(lines.first, CsvExporter.header.join(';'));
      // início, +2, undo, +3, fim, SALDO_FINAL
      expect(lines, hasLength(1 + 5 + 1));
      expect(lines.last.split(';')[4], 'SALDO_FINAL');
      expect(lines.last.split(';')[7], '3');
      // data/hora local e id da sessão
      expect(lines[2].split(';')[0], h.session.id);
      expect(lines[2].split(';')[3], matches(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$'));
    });

    test('escapa separador, aspas e fórmulas', () {
      expect(CsvExporter.escape('a;b'), '"a;b"');
      expect(CsvExporter.escape('diz "oi"'), '"diz ""oi"""');
      expect(CsvExporter.escape('=SOMA(A1)'), "'=SOMA(A1)");
      expect(CsvExporter.escape('-5'), '-5');
      expect(CsvExporter.escape('Portaria'), 'Portaria');
    });
  });

  group('Limites Grátis/Pro', () {
    test('grátis: até 5 contadores e 30 sessões visíveis', () {
      expect(PlanLimits.free.canCreateCounter(4), isTrue);
      expect(PlanLimits.free.canCreateCounter(5), isFalse);
      final sessions = List.generate(40, (i) => i);
      expect(PlanLimits.free.visibleSessions(sessions), hasLength(30));
    });

    test('pro: ilimitado', () {
      expect(PlanLimits.pro.canCreateCounter(1000), isTrue);
      expect(PlanLimits.pro.visibleSessions(List.generate(40, (i) => i)),
          hasLength(40));
    });
  });
}
