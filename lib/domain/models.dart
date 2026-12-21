/// Modelos do domínio (seção 8 da proposta). Sem dependência de Flutter/Drift.
library;

enum EventType {
  increment('INCREMENT'),
  decrement('DECREMENT'),
  undo('UNDO'),
  reset('RESET'),
  sessionStart('SESSION_START'),
  sessionPause('SESSION_PAUSE'),
  sessionResume('SESSION_RESUME'),
  sessionEnd('SESSION_END');

  const EventType(this.code);

  /// Código estável gravado no banco e no CSV.
  final String code;

  /// Eventos que alteram o saldo e podem ser desfeitos.
  bool get isUndoable =>
      this == EventType.increment ||
      this == EventType.decrement ||
      this == EventType.reset;

  static EventType fromCode(String code) => values.firstWhere(
        (e) => e.code == code,
        orElse: () => throw FormatException('Tipo de evento desconhecido: $code'),
      );
}

enum SessionStatus {
  active('ACTIVE'),
  paused('PAUSED'),
  ended('ENDED');

  const SessionStatus(this.code);
  final String code;

  bool get isOpen => this != SessionStatus.ended;

  static SessionStatus fromCode(String code) => values.firstWhere(
        (e) => e.code == code,
        orElse: () => throw FormatException('Status desconhecido: $code'),
      );
}

class CounterGroup {
  const CounterGroup({
    required this.id,
    required this.name,
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class Counter {
  const Counter({
    required this.id,
    this.groupId,
    required this.name,
    this.colorValue = 0xFF00796B,
    this.step = 1,
    this.initialValue = 0,
    this.auditable = true,
    this.soundEnabled = false,
    this.vibrationEnabled = true,
    this.archived = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? groupId;
  final String name;
  final int colorValue;

  /// Incremento aplicado a cada toque (RF-03).
  final int step;

  /// Valor inicial de cada nova sessão (RN-01).
  final int initialValue;

  /// Modo auditável: desfazer cria vínculo de reversão (RN-03).
  final bool auditable;
  final bool soundEnabled;
  final bool vibrationEnabled;
  final bool archived;
  final DateTime createdAt;
  final DateTime updatedAt;

  Counter copyWith({
    String? groupId,
    bool clearGroup = false,
    String? name,
    int? colorValue,
    int? step,
    int? initialValue,
    bool? auditable,
    bool? soundEnabled,
    bool? vibrationEnabled,
    bool? archived,
    DateTime? updatedAt,
  }) =>
      Counter(
        id: id,
        groupId: clearGroup ? null : (groupId ?? this.groupId),
        name: name ?? this.name,
        colorValue: colorValue ?? this.colorValue,
        step: step ?? this.step,
        initialValue: initialValue ?? this.initialValue,
        auditable: auditable ?? this.auditable,
        soundEnabled: soundEnabled ?? this.soundEnabled,
        vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
        archived: archived ?? this.archived,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

class Session {
  const Session({
    required this.id,
    required this.counterId,
    required this.status,
    required this.startedAt,
    this.endedAt,
    required this.initialBalance,
    required this.currentBalance,
    required this.auditable,
  });

  final String id;
  final String counterId;
  final SessionStatus status;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int initialBalance;

  /// Cache do saldo, atualizado na mesma transação do evento (D-04).
  final int currentBalance;

  /// Modo fixado ao iniciar a sessão (D-02).
  final bool auditable;

  Session copyWith({
    SessionStatus? status,
    DateTime? endedAt,
    int? currentBalance,
  }) =>
      Session(
        id: id,
        counterId: counterId,
        status: status ?? this.status,
        startedAt: startedAt,
        endedAt: endedAt ?? this.endedAt,
        initialBalance: initialBalance,
        currentBalance: currentBalance ?? this.currentBalance,
        auditable: auditable,
      );
}

class CountEvent {
  const CountEvent({
    required this.id,
    required this.sessionId,
    required this.seq,
    required this.type,
    this.amount = 0,
    required this.at,
    this.revertsEventId,
    this.note,
  });

  final String id;
  final String sessionId;

  /// Sequência única por sessão (D-03).
  final int seq;
  final EventType type;

  /// Quantidade do incremento/decremento; no RESET, o saldo anterior (RN-05).
  final int amount;
  final DateTime at;

  /// Preenchido apenas em eventos UNDO (RN-03).
  final String? revertsEventId;
  final String? note;
}
