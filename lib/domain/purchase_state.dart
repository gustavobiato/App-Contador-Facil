import 'plan_limits.dart';

/// Id do produto na Google Play (seção 9.1 da proposta).
const proProductId = 'contador_facil_pro_lifetime';

enum ProStatus { free, pro }

/// Entidade PurchaseState (seção 8): cópia local do que a loja confirmou,
/// para o app funcionar offline. A fonte da verdade é a loja (restaurar compra).
class PurchaseState {
  const PurchaseState({
    this.status = ProStatus.free,
    this.source,
    this.verifiedAt,
    this.misses = 0,
  });

  final ProStatus status;

  /// De onde veio a confirmação: `play`, `debug`…
  final String? source;
  final DateTime? verifiedAt;

  /// Quantas conferências seguidas a loja NÃO mostrou a compra (ver
  /// [applyProCheck]). Zera quando a loja confirma de novo.
  final int misses;

  bool get isPro => status == ProStatus.pro;
  PlanLimits get limits => isPro ? PlanLimits.pro : PlanLimits.free;

  factory PurchaseState.pro({required String source, required DateTime at}) =>
      PurchaseState(status: ProStatus.pro, source: source, verifiedAt: at);

  static const _status = 'pro_status';
  static const _source = 'pro_source';
  static const _verifiedAt = 'pro_verified_at';
  static const _misses = 'pro_misses';

  /// Sempre grava as quatro chaves (vazio = ausente), para que voltar a Grátis
  /// (reembolso) apague a origem e a data antigas.
  Map<String, String> toMap() => {
        _status: status.name,
        _source: source ?? '',
        _verifiedAt: verifiedAt?.toUtc().toIso8601String() ?? '',
        _misses: misses.toString(),
      };

  /// Qualquer valor ausente ou desconhecido vira Grátis.
  factory PurchaseState.fromMap(Map<String, String> m) {
    final status = ProStatus.values.asNameMap()[m[_status]] ?? ProStatus.free;
    if (status == ProStatus.free) return const PurchaseState();
    final source = m[_source];
    final at = m[_verifiedAt];
    return PurchaseState(
      status: status,
      source: source == null || source.isEmpty ? null : source,
      verifiedAt: at == null || at.isEmpty ? null : DateTime.tryParse(at),
      misses: int.tryParse(m[_misses] ?? '') ?? 0,
    );
  }
}

/// O que a loja respondeu quando o app conferiu se o Pro ainda vale.
enum PurchaseCheck {
  /// A loja listou a compra do Pro.
  stillOwned,

  /// A loja respondeu sem erro e a compra não está na lista (reembolso,
  /// estorno ou outra conta do Google).
  notOwned,

  /// Sem resposta confiável (offline, erro, pagamento pendente): não decide.
  unknown,
}

/// Quantas conferências seguidas sem a compra são necessárias para tirar o Pro.
/// Duas, em aberturas diferentes do app, para um erro isolado da loja ou um
/// aparelho sem a conta do Google nunca tirar de quem pagou.
const proRevokeAfterMisses = 2;

/// Aplica o resultado de uma conferência ao estado gravado (só para Pro).
/// Quem pagou não perde o Pro por dúvida: só `notOwned` repetido revoga, e
/// "Restaurar compra" devolve se a loja ainda reconhecer a compra.
PurchaseState applyProCheck(
  PurchaseState state,
  PurchaseCheck check, {
  required DateTime now,
}) {
  if (!state.isPro) return state;
  switch (check) {
    case PurchaseCheck.unknown:
      return state;
    case PurchaseCheck.stillOwned:
      return PurchaseState(
        status: ProStatus.pro,
        source: state.source,
        verifiedAt: now,
      );
    case PurchaseCheck.notOwned:
      final misses = state.misses + 1;
      if (misses >= proRevokeAfterMisses) return const PurchaseState();
      return PurchaseState(
        status: ProStatus.pro,
        source: state.source,
        verifiedAt: state.verifiedAt,
        misses: misses,
      );
  }
}
