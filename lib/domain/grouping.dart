import 'models.dart';

/// Uma seção da tela Início: um grupo e seus contadores (RF-10).
/// `group == null` é a seção "Sem grupo".
class CounterSection {
  const CounterSection(this.group, this.counters);
  final CounterGroup? group;
  final List<Counter> counters;
}

abstract final class Grouping {
  /// "Sem grupo" vem primeiro (contadores novos aparecem no topo); depois os
  /// grupos por `sortOrder` e nome. Grupos vazios continuam aparecendo.
  /// Contador que aponta para grupo inexistente cai em "Sem grupo".
  /// A ordem dos contadores dentro de cada seção é a da lista recebida.
  static List<CounterSection> sections(
    List<CounterGroup> groups,
    List<Counter> counters,
  ) {
    final sorted = [...groups]..sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        return byOrder != 0
            ? byOrder
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    final known = {for (final g in sorted) g.id};
    final byGroup = <String?, List<Counter>>{};
    for (final c in counters) {
      final key = known.contains(c.groupId) ? c.groupId : null;
      (byGroup[key] ??= []).add(c);
    }
    final loose = byGroup[null] ?? const <Counter>[];
    return [
      if (loose.isNotEmpty) CounterSection(null, loose),
      for (final g in sorted) CounterSection(g, byGroup[g.id] ?? const []),
    ];
  }
}
