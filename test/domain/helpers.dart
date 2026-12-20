import 'package:contador_facil/domain/counting_engine.dart';
import 'package:contador_facil/domain/models.dart';

/// Motor com IDs e relógio determinísticos.
class Harness {
  Harness({bool auditable = true, int initialValue = 0, bool allowNegative = false}) {
    engine = CountingEngine(
      newId: () => 'id${_id++}',
      now: () => _clock = _clock.add(const Duration(seconds: 1)),
      allowNegative: allowNegative,
    );
    counter = Counter(
      id: 'c1',
      name: 'Portaria',
      auditable: auditable,
      initialValue: initialValue,
      createdAt: DateTime(2026, 12, 20),
      updatedAt: DateTime(2026, 12, 20),
    );
    final started = engine.startSession(counter);
    session = started.session;
    events = [started.startEvent];
  }

  var _id = 1;
  var _clock = DateTime(2026, 12, 20, 8);
  late final CountingEngine engine;
  late final Counter counter;
  late Session session;
  late List<CountEvent> events;

  /// Aplica o plano como o repositório faria.
  CommandPlan run(CountCommand command) {
    final plan = engine.plan(session, events, command);
    events = [
      ...events.where((e) => !plan.deleteEventIds.contains(e.id)),
      ...plan.insert,
    ];
    session = plan.session;
    return plan;
  }
}
