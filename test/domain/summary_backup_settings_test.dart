import 'dart:convert';

import 'package:contador_facil/domain/app_settings.dart';
import 'package:contador_facil/domain/backup_codec.dart';
import 'package:contador_facil/domain/counting_engine.dart';
import 'package:contador_facil/domain/models.dart';
import 'package:contador_facil/domain/session_summary.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Matcher throwsBackup(BackupErrorCode code) => throwsA(
      isA<BackupException>().having((e) => e.code, 'code', code),
    );

BackupData _sample() {
  final h = Harness();
  h.run(const Increment(3));
  h.run(const Undo());
  h.run(const Increment(2));
  h.run(const EndSession());
  return BackupData(
    groups: const [],
    counters: [h.counter],
    sessions: [h.session],
    events: h.events,
  );
}

String _encode(BackupData d) => BackupCodec.encode(
      d,
      appVersion: '0.1.0',
      createdAt: DateTime.utc(2026, 12, 20, 22),
    );

void main() {
  group('Resumo da sessão', () {
    test('conta toques válidos, correções, zeramentos e saldo', () {
      final h = Harness();
      h.run(const Increment(1)); // +1
      h.run(const Increment(5)); // +5 (desfeito)
      h.run(const Undo());
      h.run(const Decrement(1));
      h.run(const Increment(4));
      h.run(const Reset());
      h.run(const Undo()); // desfaz o zeramento
      h.run(const EndSession());

      final s = SessionSummary.of(h.session, h.events, now: DateTime(2030));
      expect(s.increments, 2);
      expect(s.incrementedTotal, 5);
      expect(s.decrements, 1);
      expect(s.corrections, 2);
      expect(s.resets, 0);
      expect(s.finalBalance, 4);
      expect(s.endedAt, isNotNull);
    });

    test('desconta o tempo pausado', () {
      // O relógio do Harness avança 1 s a cada chamada de now().
      final h = Harness();
      h.run(const Increment(1));
      h.run(const Pause());
      h.run(const Resume());
      h.run(const EndSession());
      final s = SessionSummary.of(h.session, h.events, now: DateTime(2030));
      expect(s.activeDuration, lessThan(s.totalDuration));
      expect(s.totalDuration - s.activeDuration, const Duration(seconds: 1));
    });

    test('formata duração', () {
      expect(SessionSummary.formatDuration(const Duration(seconds: 45)), '45s');
      expect(SessionSummary.formatDuration(const Duration(minutes: 12, seconds: 3)),
          '12min 03s');
      expect(SessionSummary.formatDuration(const Duration(hours: 1, minutes: 5)),
          '1h 05min');
    });
  });

  group('Backup (RF-12)', () {
    test('ida e volta preserva os dados', () {
      final original = _sample();
      final (manifest, data) = BackupCodec.decode(_encode(original));
      expect(manifest.schemaVersion, currentBackupSchema);
      expect(manifest.events, original.events.length);
      expect(data.counters.single.name, 'Portaria');
      expect(data.sessions.single.currentBalance, 2);
      expect(data.sessions.single.status, SessionStatus.ended);
      expect(data.events.map((e) => e.id), original.events.map((e) => e.id));
    });

    test('arquivo que não é JSON', () {
      expect(() => BackupCodec.decode('não sou json'),
          throwsBackup(BackupErrorCode.notJson));
    });

    test('JSON de outro formato', () {
      expect(() => BackupCodec.decode('{"a":1}'),
          throwsBackup(BackupErrorCode.wrongFormat));
    });

    test('arquivo corrompido ou editado', () {
      final text = _encode(_sample()).replaceFirst('Portaria', 'Portaria 2');
      expect(() => BackupCodec.decode(text),
          throwsBackup(BackupErrorCode.checksumMismatch));
    });

    test('versão mais nova que o app', () {
      final json = jsonDecode(_encode(_sample())) as Map<String, Object?>;
      (json['manifest']! as Map<String, Object?>)['schemaVersion'] =
          currentBackupSchema + 1;
      expect(() => BackupCodec.decode(jsonEncode(json)),
          throwsBackup(BackupErrorCode.unsupportedVersion));
    });

    test('saldo que não confere com o histórico', () {
      final d = _sample();
      final broken = BackupData(
        groups: d.groups,
        counters: d.counters,
        sessions: [d.sessions.single.copyWith(currentBalance: 99)],
        events: d.events,
      );
      expect(() => BackupCodec.decode(_encode(broken)),
          throwsBackup(BackupErrorCode.balanceMismatch));
    });

    test('evento órfão', () {
      final d = _sample();
      final broken = BackupData(
        groups: d.groups,
        counters: d.counters,
        sessions: const [],
        events: d.events,
      );
      expect(() => BackupCodec.decode(_encode(broken)),
          throwsBackup(BackupErrorCode.brokenReference));
    });
  });

  group('Configurações', () {
    test('ida e volta e valores padrão', () {
      const s = AppSettings(theme: ThemePreference.dark, volumeKeys: false);
      final back = AppSettings.fromMap(s.toMap());
      expect(back.theme, ThemePreference.dark);
      expect(back.volumeKeys, isFalse);
      expect(back.keepScreenOn, isTrue);
      final defaults = AppSettings.fromMap({'theme': 'roxo', 'volume_keys': 'x'});
      expect(defaults.theme, ThemePreference.system);
      expect(defaults.volumeKeys, isTrue);
    });
  });
}
