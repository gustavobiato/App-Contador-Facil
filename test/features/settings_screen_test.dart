import 'dart:convert';
import 'dart:typed_data';

import 'package:contador_facil/domain/backup_codec.dart';
import 'package:contador_facil/domain/counting_engine.dart';
import 'package:contador_facil/domain/models.dart';
import 'package:contador_facil/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

/// Testes de tela de Configurações: restaurar (RF-12) e apagar tudo (seção 14).
void main() {
  late int ids;

  Future<ScreenEnv> open(WidgetTester tester) async {
    ids = 0;
    useTallScreen(tester);
    final env = await startEnv(tester);
    await tester.pumpWidget(appFor(env, const SettingsScreen()));
    await settle(tester);
    return env;
  }

  /// Cria histórico e deixa em `pickedFile` um backup dele; depois adiciona um
  /// contador "extra" que o backup NÃO tem (some se a restauração valer).
  Future<void> prepareBackupAndExtra(WidgetTester tester, ScreenEnv env) async {
    await tester.runAsync(() async {
      final engine = CountingEngine(newId: () => 'id${ids++}', now: DateTime.now);
      await env.repo.openOrStart(testCounter, engine);
      final data = await env.repo.exportAll();
      env.pickedFile = Uint8List.fromList(utf8.encode(BackupCodec.encode(
        data,
        appVersion: 'test',
        createdAt: DateTime(2026, 12, 20, 10),
      )));
      await env.repo.upsertCounter(Counter(
        id: 'extra',
        name: 'Extra',
        createdAt: DateTime(2026, 12, 20),
        updatedAt: DateTime(2026, 12, 20),
      ));
    });
  }

  Future<List<String>> counterIds(WidgetTester tester, ScreenEnv env) async {
    final rows = await tester.runAsync(() => env.db.select(env.db.counters).get());
    return rows!.map((r) => r.id).toList()..sort();
  }

  group('restaurar backup (RF-12)', () {
    testWidgets('mostra o conteúdo e só substitui depois de confirmar',
        (tester) async {
      final env = await open(tester);
      await prepareBackupAndExtra(tester, env);

      await tester.tap(find.text('Restaurar backup'));
      await settle(tester);

      expect(find.text('Restaurar este backup?'), findsOneWidget);
      expect(find.textContaining('1 contadores'), findsOneWidget);
      // Ainda nada mudou.
      expect(await counterIds(tester, env), ['c1', 'extra']);

      await tester.tap(find.text('Substituir'));
      await settle(tester);

      expect(find.text('Backup restaurado.'), findsOneWidget);
      expect(await counterIds(tester, env), ['c1']);
      await env.close(tester);
    });

    testWidgets('cancelar mantém os dados atuais', (tester) async {
      final env = await open(tester);
      await prepareBackupAndExtra(tester, env);

      await tester.tap(find.text('Restaurar backup'));
      await settle(tester);
      await tester.tap(find.text('Cancelar'));
      await settle(tester);

      expect(await counterIds(tester, env), ['c1', 'extra']);
      expect(find.text('Backup restaurado.'), findsNothing);
      await env.close(tester);
    });

    testWidgets('arquivo que não é backup é recusado sem mexer nos dados',
        (tester) async {
      final env = await open(tester);
      await prepareBackupAndExtra(tester, env);
      env.pickedFile = Uint8List.fromList(utf8.encode('isto não é um backup'));

      await tester.tap(find.text('Restaurar backup'));
      await settle(tester);

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Restaurar este backup?'), findsNothing);
      expect(await counterIds(tester, env), ['c1', 'extra']);
      await env.close(tester);
    });

    testWidgets('backup adulterado é recusado', (tester) async {
      final env = await open(tester);
      await prepareBackupAndExtra(tester, env);
      final text = utf8.decode(env.pickedFile!).replaceFirst('Portaria', 'Adulterado');
      env.pickedFile = Uint8List.fromList(utf8.encode(text));

      await tester.tap(find.text('Restaurar backup'));
      await settle(tester);

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Restaurar este backup?'), findsNothing);
      expect(await counterIds(tester, env), ['c1', 'extra']);
      await env.close(tester);
    });

    testWidgets('desistir de escolher o arquivo não faz nada', (tester) async {
      final env = await open(tester);
      env.pickedFile = null;

      await tester.tap(find.text('Restaurar backup'));
      await settle(tester);

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      await env.close(tester);
    });
  });

  group('apagar todos os dados', () {
    testWidgets('exige digitar APAGAR e então limpa tudo', (tester) async {
      final env = await open(tester);

      await tester.tap(find.text('Apagar todos os dados'));
      await settle(tester);
      expect(find.text('Apagar todos os dados?'), findsOneWidget);

      FilledButton confirm() => tester.widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Apagar tudo'),
          );
      expect(confirm().onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'apagar');
      await tester.pump();
      expect(confirm().onPressed, isNotNull);

      await tester.tap(find.widgetWithText(FilledButton, 'Apagar tudo'));
      await settle(tester);

      expect(find.text('Todos os dados foram apagados.'), findsOneWidget);
      expect(await counterIds(tester, env), isEmpty);
      await env.close(tester);
    });

    testWidgets('cancelar não apaga nada', (tester) async {
      final env = await open(tester);

      await tester.tap(find.text('Apagar todos os dados'));
      await settle(tester);
      await tester.tap(find.text('Cancelar'));
      await settle(tester);

      expect(await counterIds(tester, env), ['c1']);
      await env.close(tester);
    });
  });
}
