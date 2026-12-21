import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/purchase_service.dart';
import '../../domain/purchase_state.dart';

/// Compra Pro (seção 7 e 11.2): benefícios, preço, restaurar e termos claros.
class ProScreen extends ConsumerStatefulWidget {
  const ProScreen({super.key});

  @override
  ConsumerState<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends ConsumerState<ProScreen> {
  bool _busy = false;

  Future<void> _run(Future<PurchaseOutcome> Function(PurchaseService) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final service = ref.read(purchaseServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final outcome = await action(service);
      if (outcome == PurchaseOutcome.purchased ||
          outcome == PurchaseOutcome.restored) {
        await ref.read(settingsRepositoryProvider).savePurchase(
              PurchaseState.pro(source: service.source, at: DateTime.now()),
            );
      }
      messenger.showSnackBar(SnackBar(content: Text(_message(outcome))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _message(PurchaseOutcome o) => switch (o) {
        PurchaseOutcome.purchased => 'Pro ativado. Obrigado!',
        PurchaseOutcome.restored => 'Compra restaurada.',
        PurchaseOutcome.nothingToRestore =>
          'Nenhuma compra encontrada nesta conta Google.',
        PurchaseOutcome.cancelled => 'Compra cancelada.',
        PurchaseOutcome.unavailable =>
          'Compras ainda não estão disponíveis nesta versão.',
        PurchaseOutcome.error =>
          'Não foi possível concluir. Tente novamente mais tarde.',
      };

  @override
  Widget build(BuildContext context) {
    final isPro = ref.watch(isProProvider);
    final product = ref.watch(productProvider).valueOrNull;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Contador Fácil Pro')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            isPro ? 'Você tem o Pro.' : 'Sem limites, sem anúncios.',
            style: text.headlineSmall,
          ),
          const SizedBox(height: 16),
          const _Benefit(Icons.all_inclusive, 'Contadores ilimitados',
              'A versão grátis permite até 5 ativos.'),
          const _Benefit(Icons.history, 'Histórico completo',
              'A grátis mostra as últimas 30 sessões.'),
          const _Benefit(Icons.block, 'Nenhum anúncio',
              'O app não pede anúncios na versão Pro.'),
          const _Benefit(Icons.palette_outlined, 'Cores adicionais',
              'Mais temas para os contadores.'),
          const SizedBox(height: 8),
          Text(
            'Exportação CSV e backup continuam grátis para sempre no app: '
            'seus dados nunca ficam presos.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 24),
          if (!isPro) ...[
            FilledButton(
              onPressed: _busy ? null : () => _run((s) => s.buyPro()),
              child: Text(product == null
                  ? 'Comprar Pro'
                  : 'Comprar Pro por ${product.price}'),
            ),
            if (product == null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Preço indisponível no momento.',
                  style: text.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
          ],
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : () => _run((s) => s.restore()),
            child: const Text('Restaurar compra'),
          ),
          const SizedBox(height: 24),
          Text(
            'Compra única, vinculada à conta Google usada na Play Store. '
            'Vale enquanto o aplicativo e a plataforma estiverem disponíveis. '
            'O app não recebe os dados do seu cartão.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit(this.icon, this.title, this.subtitle);
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(title),
        subtitle: Text(subtitle),
      );
}
