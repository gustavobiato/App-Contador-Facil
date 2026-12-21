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
  });

  final ProStatus status;

  /// De onde veio a confirmação: `play`, `debug`…
  final String? source;
  final DateTime? verifiedAt;

  bool get isPro => status == ProStatus.pro;
  PlanLimits get limits => isPro ? PlanLimits.pro : PlanLimits.free;

  factory PurchaseState.pro({required String source, required DateTime at}) =>
      PurchaseState(status: ProStatus.pro, source: source, verifiedAt: at);

  static const _status = 'pro_status';
  static const _source = 'pro_source';
  static const _verifiedAt = 'pro_verified_at';

  /// Sempre grava as três chaves (vazio = ausente), para que voltar a Grátis
  /// (reembolso) apague a origem e a data antigas.
  Map<String, String> toMap() => {
        _status: status.name,
        _source: source ?? '',
        _verifiedAt: verifiedAt?.toUtc().toIso8601String() ?? '',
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
    );
  }
}
