import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

/// Boas-vindas: três benefícios e começar sem cadastro (seção 7).
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              Text('Contador Fácil', style: text.displaySmall),
              const SizedBox(height: 8),
              Text('Conte, corrija e exporte.', style: text.titleLarge),
              const SizedBox(height: 32),
              const _Benefit(Icons.block, 'Sem anúncios durante a contagem'),
              const _Benefit(Icons.undo, 'Desfaça erros sem perder o resto'),
              const _Benefit(
                  Icons.history, 'Cada toque pode ficar registrado e ser exportado'),
              const Spacer(),
              Text(
                'Funciona offline e sem cadastro. Seus dados ficam no aparelho.',
                style: text.bodyMedium,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => ref.read(settingsRepositoryProvider).save(
                        ref.read(currentSettingsProvider).copyWith(welcomeSeen: true),
                      ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: Text('Começar sem cadastro'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyLarge)),
          ],
        ),
      );
}
