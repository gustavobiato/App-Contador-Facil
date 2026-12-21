import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Fronteiras com plugins do aparelho. O app só conhece estas interfaces, o que
/// permite trocar por versões falsas nos testes de tela.

/// Tela sempre ligada durante a contagem (RF-09).
abstract interface class ScreenAwake {
  Future<void> enable();
  Future<void> disable();
}

class WakelockScreenAwake implements ScreenAwake {
  const WakelockScreenAwake();

  @override
  Future<void> enable() => WakelockPlus.enable();

  @override
  Future<void> disable() => WakelockPlus.disable();
}

/// Escolhe o arquivo de backup (RF-12). `null` = o usuário desistiu.
typedef BackupFilePicker = Future<Uint8List?> Function();

Future<Uint8List?> pickBackupFileFromDevice() async {
  final picked = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['json'],
    withData: true,
  );
  return picked?.files.single.bytes;
}
