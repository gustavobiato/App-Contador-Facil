import 'dart:convert';

import 'package:share_plus/share_plus.dart';

import '../domain/csv_exporter.dart';
import '../domain/models.dart';

/// Compartilha pelo seletor do Android, sem permissão de armazenamento
/// (seção 14.1 da proposta).
abstract final class Sharing {
  static Future<void> shareSessionCsv({
    required Counter counter,
    required Session session,
    required List<CountEvent> events,
  }) {
    final csv = CsvExporter.exportSession(
      counter: counter,
      session: session,
      events: events,
      exportedAt: DateTime.now(),
    );
    final stamp = CsvExporter.formatLocal(session.startedAt)
        .replaceAll(RegExp(r'[^0-9]'), '');
    return _shareText(
      csv,
      name: '${safeFileName(counter.name)}_$stamp.csv',
      mimeType: 'text/csv',
      subject: 'Contagem ${counter.name}',
    );
  }

  static Future<void> shareBackup(String json) {
    final stamp = CsvExporter.formatLocal(DateTime.now())
        .replaceAll(RegExp(r'[^0-9]'), '');
    return _shareText(
      json,
      name: 'contador_facil_backup_$stamp.json',
      mimeType: 'application/json',
      subject: 'Backup do Contador Fácil',
    );
  }

  /// Apenas letras, números, espaço, `-` e `_`.
  static String safeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[^\p{L}\p{N} _-]', unicode: true), '_').trim();
    return cleaned.isEmpty ? 'contador' : cleaned;
  }

  static Future<void> _shareText(
    String text, {
    required String name,
    required String mimeType,
    required String subject,
  }) =>
      Share.shareXFiles(
        [XFile.fromData(utf8.encode(text), mimeType: mimeType, name: name)],
        subject: subject,
      );
}
