import 'package:contador_facil/features/common/text_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regressão: o campo de texto não pode ser descartado enquanto a animação de
/// saída do diálogo ainda o desenha ("TextEditingController used after dispose").
void main() {
  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) {
        ctx = c;
        return const Scaffold();
      }),
    ));
    return ctx;
  }

  group('confirmByTyping', () {
    testWidgets('só habilita depois da palavra e fecha sem erro', (tester) async {
      final ctx = await pumpHost(tester);
      final result = confirmByTyping(
        ctx,
        title: 'Zerar?',
        body: 'Corpo',
        word: 'ZERAR',
        confirmLabel: 'Zerar',
      );
      await tester.pumpAndSettle();

      FilledButton button() => tester.widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Zerar'),
          );
      expect(button().onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'zer');
      await tester.pump();
      expect(button().onPressed, isNull);

      await tester.enterText(find.byType(TextField), ' zerar ');
      await tester.pump();
      expect(button().onPressed, isNotNull);

      await tester.tap(find.widgetWithText(FilledButton, 'Zerar'));
      await tester.pumpAndSettle();

      expect(await result, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('cancelar devolve falso e fecha sem erro', (tester) async {
      final ctx = await pumpHost(tester);
      final result = confirmByTyping(
        ctx,
        title: 'Apagar?',
        body: 'Corpo',
        word: 'APAGAR',
        confirmLabel: 'Apagar tudo',
        destructive: true,
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'apag');
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(await result, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tocar fora fecha sem erro e conta como cancelado',
        (tester) async {
      final ctx = await pumpHost(tester);
      final result = confirmByTyping(
        ctx,
        title: 'Zerar?',
        body: 'Corpo',
        word: 'ZERAR',
        confirmLabel: 'Zerar',
      );
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(await result, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('askText', () {
    testWidgets('salva o texto sem espaços nas pontas', (tester) async {
      final ctx = await pumpHost(tester);
      final result = askText(ctx, title: 'Novo grupo', label: 'Nome do grupo');
      await tester.pumpAndSettle();

      FilledButton save() =>
          tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Salvar'));
      expect(save().onPressed, isNull); // vazio

      await tester.enterText(find.byType(TextField), '  Evento  ');
      await tester.pump();
      expect(save().onPressed, isNotNull);

      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      await tester.pumpAndSettle();

      expect(await result, 'Evento');
      expect(tester.takeException(), isNull);
    });

    testWidgets('mostra o valor inicial e cancelar devolve nulo', (tester) async {
      final ctx = await pumpHost(tester);
      final result = askText(
        ctx,
        title: 'Renomear grupo',
        label: 'Nome do grupo',
        initial: 'Antigo',
      );
      await tester.pumpAndSettle();
      expect(find.text('Antigo'), findsOneWidget);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(await result, isNull);
      expect(tester.takeException(), isNull);
    });
  });
}
