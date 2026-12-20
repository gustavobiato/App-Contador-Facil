import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/counting_repository.dart';
import '../../domain/counting_engine.dart';
import '../../domain/models.dart';

/// Estado da tela de contagem. Comandos são enfileirados para que toques
/// rápidos nunca se sobreponham (cenário "Concorrência"), e a interface só
/// muda depois que o evento foi gravado (RN-06 / RN-07).
class CountingController extends ChangeNotifier {
  CountingController({
    required this.counter,
    required this.repository,
    required this.engine,
  });

  final Counter counter;
  final CountingRepository repository;
  final CountingEngine engine;

  Session? session;
  List<CountEvent> events = const [];
  String? lastError;
  bool locked = false;

  Future<void> _queue = Future.value();

  bool get ready => session != null;
  int get balance => session?.currentBalance ?? 0;
  bool get isActive => session?.status == SessionStatus.active;
  bool get isPaused => session?.status == SessionStatus.paused;
  bool get isEnded => session?.status == SessionStatus.ended;

  Future<void> load() async {
    final (s, e) = await repository.openOrStart(counter, engine);
    session = s;
    events = e;
    notifyListeners();
  }

  /// Retorna `true` se o comando foi gravado.
  Future<bool> send(CountCommand command) {
    final completer = Completer<bool>();
    _queue = _queue.then((_) async {
      completer.complete(await _apply(command));
    });
    return completer.future;
  }

  Future<bool> _apply(CountCommand command) async {
    final current = session;
    if (current == null) return false;
    try {
      final plan = engine.plan(current, events, command);
      await repository.applyPlan(current, plan);
      events = [
        ...events.where((e) => !plan.deleteEventIds.contains(e.id)),
        ...plan.insert,
      ];
      session = plan.session;
      lastError = null;
      notifyListeners();
      return true;
    } on DomainException catch (e) {
      lastError = e.message;
      notifyListeners();
      return false;
    } on StaleSessionException {
      await load();
      return false;
    }
  }

  void toggleLock() {
    locked = !locked;
    notifyListeners();
  }

  /// Nova sessão depois de encerrar (RN-04).
  Future<void> startNew() async {
    if (!isEnded) return;
    session = null;
    events = const [];
    notifyListeners();
    await load();
  }
}
