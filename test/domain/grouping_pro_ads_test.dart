import 'package:contador_facil/domain/ad_policy.dart';
import 'package:contador_facil/domain/app_settings.dart';
import 'package:contador_facil/domain/grouping.dart';
import 'package:contador_facil/domain/models.dart';
import 'package:contador_facil/domain/plan_limits.dart';
import 'package:contador_facil/domain/purchase_state.dart';
import 'package:flutter_test/flutter_test.dart';

final _t = DateTime(2026, 12, 20);

CounterGroup _group(String id, String name, {int order = 0}) => CounterGroup(
      id: id,
      name: name,
      sortOrder: order,
      createdAt: _t,
      updatedAt: _t,
    );

Counter _counter(String id, {String? groupId}) => Counter(
      id: id,
      groupId: groupId,
      name: id,
      createdAt: _t,
      updatedAt: _t,
    );

void main() {
  group('Agrupamento (RF-10)', () {
    test('sem grupos: uma seção sem cabeçalho', () {
      final s = Grouping.sections(const [], [_counter('a'), _counter('b')]);
      expect(s, hasLength(1));
      expect(s.single.group, isNull);
      expect(s.single.counters.map((c) => c.id), ['a', 'b']);
    });

    test('sem grupo primeiro; grupos por ordem e nome; vazio aparece', () {
      final groups = [
        _group('g2', 'Zebra'),
        _group('g1', 'alfa'),
        _group('g3', 'Primeiro', order: -1),
        _group('g4', 'Vazio', order: 9),
      ];
      final counters = [
        _counter('c1', groupId: 'g2'),
        _counter('c2'),
        _counter('c3', groupId: 'g1'),
      ];
      final s = Grouping.sections(groups, counters);
      expect(s.map((e) => e.group?.id), [null, 'g3', 'g1', 'g2', 'g4']);
      expect(s.first.counters.single.id, 'c2');
      expect(s.last.counters, isEmpty);
    });

    test('contador com grupo inexistente cai em "sem grupo"', () {
      final s = Grouping.sections(
        [_group('g1', 'A')],
        [_counter('c1', groupId: 'sumiu')],
      );
      expect(s.first.group, isNull);
      expect(s.first.counters.single.id, 'c1');
    });

    test('copyWith: trocar e limpar grupo', () {
      final c = _counter('c1', groupId: 'g1');
      expect(c.copyWith(groupId: 'g2').groupId, 'g2');
      expect(c.copyWith(name: 'x').groupId, 'g1');
      expect(c.copyWith(clearGroup: true).groupId, isNull);
    });
  });

  group('Estado Pro', () {
    test('ida e volta', () {
      final at = DateTime.utc(2026, 12, 20, 22);
      final back = PurchaseState.fromMap(
        PurchaseState.pro(source: 'play', at: at).toMap(),
      );
      expect(back.isPro, isTrue);
      expect(back.source, 'play');
      expect(back.verifiedAt, at);
      expect(back.limits.maxActiveCounters, isNull);
    });

    test('ausente ou desconhecido vira grátis', () {
      expect(PurchaseState.fromMap(const {}).isPro, isFalse);
      expect(PurchaseState.fromMap({'pro_status': 'platina'}).isPro, isFalse);
      expect(PurchaseState.fromMap(const {}).limits.maxActiveCounters, 5);
    });

    test('voltar a grátis limpa origem e data', () {
      final m = const PurchaseState().toMap();
      expect(m['pro_status'], 'free');
      expect(m['pro_source'], '');
      expect(m['pro_verified_at'], '');
    });

    test('produto', () => expect(proProductId, 'contador_facil_pro_lifetime'));
  });

  group('Política de anúncios (RN-10)', () {
    bool allows(AdSurface s,
            {bool pro = false, bool enabled = true, bool consent = true}) =>
        AdPolicy.allowsBanner(
          surface: s,
          isPro: pro,
          adsEnabled: enabled,
          consentReady: consent,
        );

    test('só Início e Configurações', () {
      for (final s in AdSurface.values) {
        final expected = s == AdSurface.home || s == AdSurface.settings;
        expect(allows(s), expected, reason: s.name);
      }
    });

    test('nunca na contagem, mesmo com tudo ligado', () {
      expect(allows(AdSurface.counting), isFalse);
    });

    test('nunca no Pro, sem build habilitado ou sem consentimento', () {
      expect(allows(AdSurface.home, pro: true), isFalse);
      expect(allows(AdSurface.home, enabled: false), isFalse);
      expect(allows(AdSurface.home, consent: false), isFalse);
    });

    test('intersticial proibido', () => expect(AdPolicy.allowsInterstitial, isFalse));
  });

  group('Configurações novas', () {
    test('welcomeSeen: padrão falso, ida e volta', () {
      expect(const AppSettings().welcomeSeen, isFalse);
      final back =
          AppSettings.fromMap(const AppSettings(welcomeSeen: true).toMap());
      expect(back.welcomeSeen, isTrue);
    });
  });

  test('limites grátis continuam os da proposta', () {
    expect(PlanLimits.free.maxActiveCounters, 5);
    expect(PlanLimits.free.maxVisibleSessions, 30);
  });

  group('Cores do tema (Pro)', () {
    test('só a cor padrão é grátis', () {
      expect(ThemeAccent.values.where((a) => a.isFree), [ThemeAccent.teal]);
      expect(ThemeAccent.free.argb, 0xFF00897B);
    });

    test('sem Pro a escolha vira a cor grátis; com Pro vale', () {
      expect(ThemeAccent.purple.forPlan(isPro: false), ThemeAccent.teal);
      expect(ThemeAccent.purple.forPlan(isPro: true), ThemeAccent.purple);
      expect(ThemeAccent.teal.forPlan(isPro: false), ThemeAccent.teal);
    });

    test('a escolha sobrevive a ida e volta e a reembolso', () {
      final s = const AppSettings().copyWith(accent: ThemeAccent.orange);
      final back = AppSettings.fromMap(s.toMap());
      expect(back.accent, ThemeAccent.orange);
      // Voltar a Grátis não apaga a escolha: só deixa de valer.
      expect(back.accent.forPlan(isPro: false), ThemeAccent.teal);
    });

    test('valor guardado desconhecido ou ausente volta ao padrão', () {
      expect(AppSettings.fromMap({'accent': 'neon'}).accent, ThemeAccent.free);
      expect(AppSettings.fromMap(const {}).accent, ThemeAccent.free);
    });

    test('cores têm nomes e valores distintos', () {
      final values = ThemeAccent.values;
      expect(values.map((a) => a.argb).toSet(), hasLength(values.length));
      expect(values.map((a) => a.label).toSet(), hasLength(values.length));
    });
  });
}
