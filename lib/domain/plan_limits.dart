/// Limites das versões Grátis e Pro (seção 5.2 da proposta).
class PlanLimits {
  const PlanLimits._({this.maxActiveCounters, this.maxVisibleSessions});

  static const free = PlanLimits._(maxActiveCounters: 5, maxVisibleSessions: 30);
  static const pro = PlanLimits._();

  /// `null` = ilimitado.
  final int? maxActiveCounters;

  /// Sessões além do limite ficam ocultas, não são apagadas (D-09).
  final int? maxVisibleSessions;

  bool canCreateCounter(int activeCounters) =>
      maxActiveCounters == null || activeCounters < maxActiveCounters!;

  /// Recebe as sessões ordenadas da mais recente para a mais antiga.
  List<T> visibleSessions<T>(List<T> newestFirst) =>
      maxVisibleSessions == null || newestFirst.length <= maxVisibleSessions!
          ? newestFirst
          : newestFirst.sublist(0, maxVisibleSessions!);
}
