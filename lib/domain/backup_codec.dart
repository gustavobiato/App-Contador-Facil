import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'ledger.dart';
import 'models.dart';

/// Backup local versionado com checksum (RF-12, entidade BackupManifest).
///
/// Formato do arquivo:
/// ```json
/// {"manifest": {...}, "data": {"groups": [...], "counters": [...], ...}}
/// ```
/// O checksum é o SHA-256 do JSON compacto de `data`.
const backupFormat = 'contador-facil-backup';
const currentBackupSchema = 1;

enum BackupErrorCode {
  notJson,
  wrongFormat,
  unsupportedVersion,
  checksumMismatch,
  countMismatch,
  brokenReference,
  duplicateEvent,
  balanceMismatch,
  invalidField,
}

class BackupException implements Exception {
  const BackupException(this.code, this.message);
  final BackupErrorCode code;
  final String message;

  @override
  String toString() => 'BackupException(${code.name}): $message';
}

class BackupData {
  const BackupData({
    required this.groups,
    required this.counters,
    required this.sessions,
    required this.events,
  });

  final List<CounterGroup> groups;
  final List<Counter> counters;
  final List<Session> sessions;
  final List<CountEvent> events;
}

class BackupManifest {
  const BackupManifest({
    required this.schemaVersion,
    required this.appVersion,
    required this.createdAt,
    required this.counters,
    required this.sessions,
    required this.events,
    required this.checksum,
  });

  final int schemaVersion;
  final String appVersion;
  final DateTime createdAt;
  final int counters;
  final int sessions;
  final int events;
  final String checksum;
}

abstract final class BackupCodec {
  static String encode(
    BackupData data, {
    required String appVersion,
    required DateTime createdAt,
  }) {
    final dataJson = _dataToJson(data);
    final manifest = {
      'format': backupFormat,
      'schemaVersion': currentBackupSchema,
      'appVersion': appVersion,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'counts': {
        'counters': data.counters.length,
        'sessions': data.sessions.length,
        'events': data.events.length,
      },
      'checksum': _checksum(dataJson),
    };
    return jsonEncode({'manifest': manifest, 'data': dataJson});
  }

  /// Valida tudo antes de devolver os dados; nada é gravado aqui.
  /// A interface só substitui a base depois que isto passa (RF-12).
  static (BackupManifest, BackupData) decode(String text) {
    final root = _parseJson(text);
    if (root is! Map<String, Object?> ||
        root['manifest'] is! Map<String, Object?> ||
        root['data'] is! Map<String, Object?>) {
      throw const BackupException(
          BackupErrorCode.wrongFormat, 'O arquivo não é um backup do Contador Fácil.');
    }
    final m = root['manifest']! as Map<String, Object?>;
    final dataJson = root['data']! as Map<String, Object?>;

    if (m['format'] != backupFormat) {
      throw const BackupException(
          BackupErrorCode.wrongFormat, 'O arquivo não é um backup do Contador Fácil.');
    }
    final schema = m['schemaVersion'];
    if (schema is! int || schema < 1 || schema > currentBackupSchema) {
      throw const BackupException(BackupErrorCode.unsupportedVersion,
          'Este backup foi criado por uma versão mais nova do app. Atualize o app.');
    }
    if (m['checksum'] != _checksum(dataJson)) {
      throw const BackupException(BackupErrorCode.checksumMismatch,
          'O arquivo está corrompido ou foi alterado.');
    }

    final data = _guard(() => _dataFromJson(dataJson));
    final counts = m['counts'];
    if (counts is! Map<String, Object?> ||
        counts['counters'] != data.counters.length ||
        counts['sessions'] != data.sessions.length ||
        counts['events'] != data.events.length) {
      throw const BackupException(
          BackupErrorCode.countMismatch, 'As contagens do backup não conferem.');
    }
    _validateIntegrity(data);

    final manifest = BackupManifest(
      schemaVersion: schema,
      appVersion: _guard(() => m['appVersion']! as String),
      createdAt: _guard(() => DateTime.parse(m['createdAt']! as String)),
      counters: data.counters.length,
      sessions: data.sessions.length,
      events: data.events.length,
      checksum: m['checksum']! as String,
    );
    return (manifest, data);
  }

  static Object? _parseJson(String text) {
    try {
      return jsonDecode(text);
    } on FormatException {
      throw const BackupException(
          BackupErrorCode.notJson, 'O arquivo não é um backup válido.');
    }
  }

  static void _validateIntegrity(BackupData d) {
    final groupIds = {for (final g in d.groups) g.id};
    final counterIds = {for (final c in d.counters) c.id};
    final sessionsById = {for (final s in d.sessions) s.id: s};

    for (final c in d.counters) {
      if (c.groupId != null && !groupIds.contains(c.groupId)) {
        throw const BackupException(
            BackupErrorCode.brokenReference, 'Contador aponta para grupo inexistente.');
      }
    }
    final eventsBySession = <String, List<CountEvent>>{};
    for (final e in d.events) {
      if (!sessionsById.containsKey(e.sessionId)) {
        throw const BackupException(
            BackupErrorCode.brokenReference, 'Evento aponta para sessão inexistente.');
      }
      (eventsBySession[e.sessionId] ??= []).add(e);
    }
    for (final s in d.sessions) {
      if (!counterIds.contains(s.counterId)) {
        throw const BackupException(
            BackupErrorCode.brokenReference, 'Sessão aponta para contador inexistente.');
      }
      final events = eventsBySession[s.id] ?? const <CountEvent>[];
      final seqs = <int>{};
      for (final e in events) {
        if (!seqs.add(e.seq)) {
          throw const BackupException(
              BackupErrorCode.duplicateEvent, 'Há eventos duplicados numa sessão.');
        }
      }
      // RN-02: o saldo gravado precisa bater com os eventos.
      if (Ledger.balance(s.initialBalance, events) != s.currentBalance) {
        throw const BackupException(BackupErrorCode.balanceMismatch,
            'O saldo de uma sessão não confere com o histórico.');
      }
    }
  }

  static T _guard<T>(T Function() read) {
    try {
      return read();
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException(
          BackupErrorCode.invalidField, 'O backup tem campos inválidos.');
    }
  }

  static String _checksum(Map<String, Object?> dataJson) =>
      sha256.convert(utf8.encode(jsonEncode(dataJson))).toString();

  // ---------- JSON ----------

  static String _date(DateTime d) => d.toUtc().toIso8601String();
  static DateTime _parseDate(Object? v) => DateTime.parse(v! as String);
  static DateTime? _parseDateOrNull(Object? v) =>
      v == null ? null : DateTime.parse(v as String);

  static Map<String, Object?> _dataToJson(BackupData d) => {
        'groups': [
          for (final g in d.groups)
            {
              'id': g.id,
              'name': g.name,
              'sortOrder': g.sortOrder,
              'createdAt': _date(g.createdAt),
              'updatedAt': _date(g.updatedAt),
            },
        ],
        'counters': [
          for (final c in d.counters)
            {
              'id': c.id,
              'groupId': c.groupId,
              'name': c.name,
              'colorValue': c.colorValue,
              'step': c.step,
              'initialValue': c.initialValue,
              'auditable': c.auditable,
              'soundEnabled': c.soundEnabled,
              'vibrationEnabled': c.vibrationEnabled,
              'archived': c.archived,
              'createdAt': _date(c.createdAt),
              'updatedAt': _date(c.updatedAt),
            },
        ],
        'sessions': [
          for (final s in d.sessions)
            {
              'id': s.id,
              'counterId': s.counterId,
              'status': s.status.code,
              'startedAt': _date(s.startedAt),
              'endedAt': s.endedAt == null ? null : _date(s.endedAt!),
              'initialBalance': s.initialBalance,
              'currentBalance': s.currentBalance,
              'auditable': s.auditable,
            },
        ],
        'events': [
          for (final e in d.events)
            {
              'id': e.id,
              'sessionId': e.sessionId,
              'seq': e.seq,
              'type': e.type.code,
              'amount': e.amount,
              'at': _date(e.at),
              'revertsEventId': e.revertsEventId,
              'note': e.note,
            },
        ],
      };

  static List<Map<String, Object?>> _list(Map<String, Object?> j, String key) =>
      (j[key]! as List<Object?>).cast<Map<String, Object?>>();

  static BackupData _dataFromJson(Map<String, Object?> j) => BackupData(
        groups: [
          for (final g in _list(j, 'groups'))
            CounterGroup(
              id: g['id']! as String,
              name: g['name']! as String,
              sortOrder: g['sortOrder']! as int,
              createdAt: _parseDate(g['createdAt']),
              updatedAt: _parseDate(g['updatedAt']),
            ),
        ],
        counters: [
          for (final c in _list(j, 'counters'))
            Counter(
              id: c['id']! as String,
              groupId: c['groupId'] as String?,
              name: c['name']! as String,
              colorValue: c['colorValue']! as int,
              step: c['step']! as int,
              initialValue: c['initialValue']! as int,
              auditable: c['auditable']! as bool,
              soundEnabled: c['soundEnabled']! as bool,
              vibrationEnabled: c['vibrationEnabled']! as bool,
              archived: c['archived']! as bool,
              createdAt: _parseDate(c['createdAt']),
              updatedAt: _parseDate(c['updatedAt']),
            ),
        ],
        sessions: [
          for (final s in _list(j, 'sessions'))
            Session(
              id: s['id']! as String,
              counterId: s['counterId']! as String,
              status: SessionStatus.fromCode(s['status']! as String),
              startedAt: _parseDate(s['startedAt']),
              endedAt: _parseDateOrNull(s['endedAt']),
              initialBalance: s['initialBalance']! as int,
              currentBalance: s['currentBalance']! as int,
              auditable: s['auditable']! as bool,
            ),
        ],
        events: [
          for (final e in _list(j, 'events'))
            CountEvent(
              id: e['id']! as String,
              sessionId: e['sessionId']! as String,
              seq: e['seq']! as int,
              type: EventType.fromCode(e['type']! as String),
              amount: e['amount']! as int,
              at: _parseDate(e['at']),
              revertsEventId: e['revertsEventId'] as String?,
              note: e['note'] as String?,
            ),
        ],
      );
}
