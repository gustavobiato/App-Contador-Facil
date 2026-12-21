import 'package:contador_facil/domain/app_settings.dart';
import 'package:contador_facil/domain/models.dart';
import 'package:contador_facil/features/counting/counting_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

/// Testes de tela da contagem: RF-02, RF-04, RF-05, RF-06, RF-08, RF-09,
/// RN-04, RN-05 e acessibilidade.
void main() {
  Future<ScreenEnv> open(
    WidgetTester tester, {
    AppSettings settings = const AppSettings(),
  }) async {
    final env = await startEnv(tester);
    await tester.pumpWidget(
      appFor(env, CountingScreen(counter: testCounter), settings: settings),
    );
    await settle(tester);
    return env;
  }

  FilledButton buttonWith(WidgetTester tester, String label) =>
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, label));

  Future<void> tapAndSettle(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await settle(tester);
  }

  testWidgets('abre com saldo zero e sessão ativa', (tester) async {
    final env = await open(tester);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('Contando'), findsOneWidget);
    expect(find.text('Portaria'), findsOneWidget);
    await env.close(tester);
  });

  testWidgets('somar e desfazer mudam o saldo na tela (RF-02, RF-05)',
      (tester) async {
    final env = await open(tester);
    for (var i = 0; i < 3; i++) {
      await tapAndSettle(tester, find.text('+1'));
    }
    expect(find.text('3'), findsOneWidget);

    await tapAndSettle(tester, find.text('Desfazer'));
    expect(find.text('2'), findsOneWidget);
    await env.close(tester);
  });

  testWidgets('subtrair abaixo de zero é recusado com mensagem', (tester) async {
    final env = await open(tester);
    await tapAndSettle(tester, find.text('−1'));
    expect(find.text('O saldo não pode ficar negativo.'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    await env.close(tester);
  });

  testWidgets('o que a tela mostra já está gravado no banco (RN-06)',
      (tester) async {
    final env = await open(tester);
    await tapAndSettle(tester, find.text('+1'));
    await tapAndSettle(tester, find.text('+1'));

    final session = await tester.runAsync(() => env.repo.openSession('c1'));
    expect(session!.currentBalance, 2);
    final events = await tester.runAsync(() => env.repo.events(session.id));
    expect(events!.where((e) => e.type == EventType.increment), hasLength(2));
    await env.close(tester);
  });

  testWidgets('bloquear toques desativa os botões; desbloquear devolve',
      (tester) async {
    final env = await open(tester);
    await tester.tap(find.byTooltip('Bloquear toques'));
    await tester.pump();

    expect(find.text('Toques bloqueados'), findsOneWidget);
    expect(buttonWith(tester, '+1').onPressed, isNull);
    expect(buttonWith(tester, '−1').onPressed, isNull);

    await tester.tap(find.byTooltip('Desbloquear'));
    await tester.pump();
    expect(buttonWith(tester, '+1').onPressed, isNotNull);
    await env.close(tester);
  });

  testWidgets('pausar bloqueia a contagem e retomar libera (RF-06)',
      (tester) async {
    final env = await open(tester);
    await tapAndSettle(tester, find.text('Pausar'));
    expect(find.text('Pausada'), findsOneWidget);
    expect(buttonWith(tester, '+1').onPressed, isNull);

    await tapAndSettle(tester, find.text('Retomar'));
    expect(find.text('Contando'), findsOneWidget);
    expect(buttonWith(tester, '+1').onPressed, isNotNull);
    await env.close(tester);
  });

  group('zerar (RF-08, RN-05)', () {
    Future<void> openResetDialog(WidgetTester tester) async {
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Zerar…'));
      await tester.pumpAndSettle();
    }

    testWidgets('só zera depois de digitar ZERAR', (tester) async {
      final env = await open(tester);
      await tapAndSettle(tester, find.text('+1'));
      await tapAndSettle(tester, find.text('+1'));
      await tapAndSettle(tester, find.text('+1'));

      await openResetDialog(tester);
      expect(find.text('Zerar contagem?'), findsOneWidget);
      expect(find.textContaining('Saldo atual: 3'), findsOneWidget);
      expect(buttonWith(tester, 'Zerar').onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'zerar');
      await tester.pump();
      expect(buttonWith(tester, 'Zerar').onPressed, isNotNull);

      await tapAndSettle(tester, find.widgetWithText(FilledButton, 'Zerar'));
      expect(find.text('0'), findsOneWidget);

      // O saldo anterior fica registrado no histórico.
      final session = await tester.runAsync(() => env.repo.openSession('c1'));
      final events = await tester.runAsync(() => env.repo.events(session!.id));
      expect(events!.any((e) => e.type == EventType.reset), isTrue);
      await env.close(tester);
    });

    testWidgets('cancelar não altera o saldo', (tester) async {
      final env = await open(tester);
      await tapAndSettle(tester, find.text('+1'));

      await openResetDialog(tester);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('1'), findsOneWidget);
      await env.close(tester);
    });

    testWidgets('com toques bloqueados não oferece zerar', (tester) async {
      final env = await open(tester);
      await tester.tap(find.byTooltip('Bloquear toques'));
      await tester.pump();

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      final item = tester.widget<PopupMenuItem<String>>(
        find.widgetWithText(PopupMenuItem<String>, 'Zerar…'),
      );
      expect(item.enabled, isFalse);
      await env.close(tester);
    });
  });

  testWidgets('encerrar vira só consulta e permite nova sessão (RN-04)',
      (tester) async {
    final env = await open(tester);
    await tapAndSettle(tester, find.text('+1'));

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Encerrar sessão'));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Confirmar'));

    expect(find.text('Sessão encerrada'), findsOneWidget);
    expect(find.text('+1'), findsNothing);
    expect(find.text('Nova sessão'), findsOneWidget);

    await tapAndSettle(tester, find.text('Nova sessão'));
    expect(find.text('Contando'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    await env.close(tester);
  });

  group('botões de volume (RF-04)', () {
    testWidgets('volume + soma e volume − subtrai', (tester) async {
      final env = await open(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.audioVolumeUp);
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.audioVolumeUp);
      await settle(tester);
      expect(find.text('2'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.audioVolumeDown);
      await settle(tester);
      expect(find.text('1'), findsOneWidget);
      await env.close(tester);
    });

    testWidgets('não conta com toques bloqueados', (tester) async {
      final env = await open(tester);
      await tester.tap(find.byTooltip('Bloquear toques'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.audioVolumeUp);
      await settle(tester);
      expect(find.text('0'), findsOneWidget);
      await env.close(tester);
    });

    testWidgets('não conta quando a opção está desligada', (tester) async {
      final env = await open(
        tester,
        settings: const AppSettings(volumeKeys: false),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.audioVolumeUp);
      await settle(tester);
      expect(find.text('0'), findsOneWidget);
      await env.close(tester);
    });

    testWidgets('não conta com a sessão pausada', (tester) async {
      final env = await open(tester);
      await tapAndSettle(tester, find.text('Pausar'));
      await tester.sendKeyEvent(LogicalKeyboardKey.audioVolumeUp);
      await settle(tester);
      expect(find.text('0'), findsOneWidget);
      await env.close(tester);
    });
  });

  group('tela ligada (RF-09)', () {
    testWidgets('liga ao abrir e desliga ao sair', (tester) async {
      final env = await open(tester);
      expect(env.awake.enabled, 1);

      await tester.pumpWidget(const SizedBox());
      expect(env.awake.disabled, 1);
      await env.close(tester);
    });

    testWidgets('respeita a configuração desligada', (tester) async {
      final env = await open(
        tester,
        settings: const AppSettings(keepScreenOn: false),
      );
      expect(env.awake.enabled, 0);
      await env.close(tester);
    });
  });

  group('acessibilidade', () {
    testWidgets('botões têm rótulo falado, alvo de toque e saldo anunciado',
        (tester) async {
      final handle = tester.ensureSemantics();
      final env = await open(tester);

      expect(find.bySemanticsLabel('Somar 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Subtrair 1'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Saldo 0')), findsOneWidget);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      await tapAndSettle(tester, find.text('+1'));
      expect(find.bySemanticsLabel(RegExp('Saldo 1')), findsOneWidget);

      handle.dispose();
      await env.close(tester);
    });

    testWidgets('fonte do sistema em 200% não estoura a tela', (tester) async {
      tester.view.physicalSize = const Size(360, 700);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final env = await open(tester);
      await tapAndSettle(tester, find.text('+1'));
      final error = tester.takeException();
      expect(
        error,
        isNull,
        reason: error is FlutterError ? error.toStringDeep() : '$error',
      );
      await env.close(tester);
    });
  });
}
