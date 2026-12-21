/// Configurações globais (entidade AppSettings, RF-09). Som e vibração ficam
/// por contador; aqui ficam as preferências do aparelho.
enum ThemePreference { system, light, dark }

/// Cor de destaque do app. Grátis: só [teal]; as demais são do Pro
/// (seção "Grátis × Pro": "cores adicionais"). `argb` evita depender do Flutter.
enum ThemeAccent {
  teal(0xFF00897B, 'Verde-água'),
  blue(0xFF1565C0, 'Azul'),
  purple(0xFF7B1FA2, 'Roxo'),
  orange(0xFFE65100, 'Laranja'),
  red(0xFFC62828, 'Vermelho'),
  green(0xFF2E7D32, 'Verde'),
  brown(0xFF6D4C41, 'Marrom'),
  slate(0xFF546E7A, 'Grafite');

  const ThemeAccent(this.argb, this.label);

  final int argb;
  final String label;

  static const free = ThemeAccent.teal;

  bool get isFree => this == free;

  /// Cor realmente usada: sem Pro (ou depois de um reembolso) volta à grátis,
  /// sem apagar a escolha guardada.
  ThemeAccent forPlan({required bool isPro}) => isPro ? this : free;
}

class AppSettings {
  const AppSettings({
    this.theme = ThemePreference.system,
    this.accent = ThemeAccent.free,
    this.keepScreenOn = true,
    this.volumeKeys = true,
    this.welcomeSeen = false,
  });

  final ThemePreference theme;

  /// Cor escolhida; vale só com Pro (ver [ThemeAccent.forPlan]).
  final ThemeAccent accent;

  /// Tela sempre ligada durante a contagem.
  final bool keepScreenOn;

  /// Botões de volume somam/subtraem durante sessão ativa (RF-04).
  final bool volumeKeys;

  /// Tela de boas-vindas já exibida (primeira abertura).
  final bool welcomeSeen;

  static const _theme = 'theme';
  static const _accent = 'accent';
  static const _keepScreenOn = 'keep_screen_on';
  static const _volumeKeys = 'volume_keys';
  static const _welcomeSeen = 'welcome_seen';

  AppSettings copyWith({
    ThemePreference? theme,
    ThemeAccent? accent,
    bool? keepScreenOn,
    bool? volumeKeys,
    bool? welcomeSeen,
  }) =>
      AppSettings(
        theme: theme ?? this.theme,
        accent: accent ?? this.accent,
        keepScreenOn: keepScreenOn ?? this.keepScreenOn,
        volumeKeys: volumeKeys ?? this.volumeKeys,
        welcomeSeen: welcomeSeen ?? this.welcomeSeen,
      );

  /// Valores ausentes ou desconhecidos voltam ao padrão.
  factory AppSettings.fromMap(Map<String, String> m) {
    const d = AppSettings();
    return AppSettings(
      theme: ThemePreference.values.asNameMap()[m[_theme]] ?? d.theme,
      accent: ThemeAccent.values.asNameMap()[m[_accent]] ?? d.accent,
      keepScreenOn: _bool(m[_keepScreenOn]) ?? d.keepScreenOn,
      volumeKeys: _bool(m[_volumeKeys]) ?? d.volumeKeys,
      welcomeSeen: _bool(m[_welcomeSeen]) ?? d.welcomeSeen,
    );
  }

  Map<String, String> toMap() => {
        _theme: theme.name,
        _accent: accent.name,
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
