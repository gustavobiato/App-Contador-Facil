/// Configurações globais (entidade AppSettings, RF-09). Som e vibração ficam
/// por contador; aqui ficam as preferências do aparelho.
enum ThemePreference { system, light, dark }

class AppSettings {
  const AppSettings({
    this.theme = ThemePreference.system,
    this.keepScreenOn = true,
    this.volumeKeys = true,
    this.welcomeSeen = false,
  });

  final ThemePreference theme;

  /// Tela sempre ligada durante a contagem.
  final bool keepScreenOn;

  /// Botões de volume somam/subtraem durante sessão ativa (RF-04).
  final bool volumeKeys;

  /// Tela de boas-vindas já exibida (primeira abertura).
  final bool welcomeSeen;

  static const _theme = 'theme';
  static const _keepScreenOn = 'keep_screen_on';
  static const _volumeKeys = 'volume_keys';
  static const _welcomeSeen = 'welcome_seen';

  AppSettings copyWith({
    ThemePreference? theme,
    bool? keepScreenOn,
    bool? volumeKeys,
    bool? welcomeSeen,
  }) =>
      AppSettings(
        theme: theme ?? this.theme,
        keepScreenOn: keepScreenOn ?? this.keepScreenOn,
        volumeKeys: volumeKeys ?? this.volumeKeys,
        welcomeSeen: welcomeSeen ?? this.welcomeSeen,
      );

  /// Valores ausentes ou desconhecidos voltam ao padrão.
  factory AppSettings.fromMap(Map<String, String> m) {
    const d = AppSettings();
    return AppSettings(
      theme: ThemePreference.values.asNameMap()[m[_theme]] ?? d.theme,
      keepScreenOn: _bool(m[_keepScreenOn]) ?? d.keepScreenOn,
      volumeKeys: _bool(m[_volumeKeys]) ?? d.volumeKeys,
      welcomeSeen: _bool(m[_welcomeSeen]) ?? d.welcomeSeen,
    );
  }

  Map<String, String> toMap() => {
        _theme: theme.name,
        _keepScreenOn: '$keepScreenOn',
        _volumeKeys: '$volumeKeys',
        _welcomeSeen: '$welcomeSeen',
      };

  static bool? _bool(String? v) => switch (v) {
        'true' => true,
        'false' => false,
        _ => null,
      };
}
