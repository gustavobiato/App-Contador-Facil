import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/sharing.dart';
import '../../domain/app_settings.dart';
import '../../domain/backup_codec.dart';
import '../../domain/ad_policy.dart';
import '../../domain/csv_exporter.dart';
import '../ads/ad_slot.dart';
import '../privacy/privacy_screen.dart';
import '../pro/pro_screen.dart';
import 'archived_counters_screen.dart';

/// Configurações (seção 7): tema, volume, tela ativa, backup, privacidade.
/// Compra Pro entra na etapa 5.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentSettingsProvider);
    void save(AppSettings next) =>
        ref.read(settingsRepositoryProvider).save(next);

    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      bottomNavigationBar: const AdSlot(surface: AdSurface.settings),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.workspace_premium_outlined),
            title: const Text('Contador Fácil Pro'),
            subtitle: Text(ref.watch(isProProvider)
                ? 'Ativo. Obrigado!'
                : 'Contadores e histórico ilimitados, sem anúncios'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const ProScreen(),
            )),
          ),
          const _Section('Aparência'),
          RadioGroup<ThemePreference>(
            groupValue: s.theme,
            onChanged: (v) {
              if (v != null) save(s.copyWith(theme: v));
            },
            child: Column(
              children: [
                for (final (value, label) in const [
                  (ThemePreference.system, 'Seguir o sistema'),
                  (ThemePreference.light, 'Claro'),
                  (ThemePreference.dark, 'Escuro'),
                ])
                  RadioListTile<ThemePreference>(
                    title: Text(label),
                    value: value,
                  ),
              ],
            ),
          ),
          const _Section('Cor do tema'),
          _AccentPicker(
            selected: s.accent.forPlan(isPro: ref.watch(isProProvider)),
            isPro: ref.watch(isProProvider),
            onPick: (a) => save(s.copyWith(accent: a)),
            onLocked: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const ProScreen(),
            )),
          ),
          const _Section('Contagem'),
          SwitchListTile(
            title: const Text('Botões de volume'),
            subtitle: const Text(
                'Volume + soma e volume − subtrai durante a sessão ativa'),
            value: s.volumeKeys,
            onChanged: (v) => save(s.copyWith(volumeKeys: v)),
          ),
          SwitchListTile(
            title: const Text('Manter tela ligada'),
            subtitle: const Text('Enquanto a tela de contagem estiver aberta'),
            value: s.keepScreenOn,
            onChanged: (v) => save(s.copyWith(keepScreenOn: v)),
          ),
          ListTile(
            leading: const Icon(Icons.archive_outlined),
            title: const Text('Contadores arquivados'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const ArchivedCountersScreen(),
            )),
          ),
          const _Section('Seus dados'),
          ListTile(
            leading: const Icon(Icons.save_alt),
            title: const Text('Fazer backup'),
            subtitle: const Text('Gera um arquivo com todos os contadores e o histórico'),
            onTap: () => _backup(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.restore),
            title: const Text('Restaurar backup'),
            subtitle: const Text('Substitui os dados atuais pelos do arquivo'),
            onTap: () => _restore(context, ref),
          ),
          ListTile(
            leading: Icon(Icons.delete_forever_outlined,
                color: Theme.of(context).colorScheme.error),
            title: Text('Apagar todos os dados',
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
            subtitle: const Text(
                'Remove contadores, grupos, sessões e histórico deste aparelho'),
            onTap: () => _wipe(context, ref),
          ),
          const _Section('Privacidade'),
          ListTile(
            leading: const Icon(Icons.policy_outlined),
            title: const Text('Política de privacidade'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const PrivacyScreen(),
            )),
          ),
          const ListTile(
            leading: Icon(Icons.lock_outline),
            title: Text('Seus dados ficam no aparelho'),
            subtitle: Text(
              'O app não pede cadastro. Contadores e histórico só saem do '
              'aparelho quando você exporta ou faz backup.',
            ),
          ),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Contador Fácil $appVersion'),
            subtitle: Text(
              'Não é instrumento certificado, fiscal, médico ou de controle '
              'oficial de acesso.',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _backup(BuildContext context, WidgetRef ref) async {
    final data = await ref.read(repositoryProvider).exportAll();
    final json = BackupCodec.encode(
      data,
      appVersion: appVersion,
      createdAt: DateTime.now(),
    );
    await Sharing.shareBackup(json);
  }

  /// Seção 14: o usuário pode excluir todos os dados locais. Confirmação
  /// reforçada, como no zerar: é preciso digitar APAGAR.
  Future<void> _wipe(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Apagar todos os dados?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Contadores, grupos, sessões e histórico serão '
                  'apagados deste aparelho. Esta ação é permanente. '
                  'Faça um backup antes, se quiser guardar algo.'),
              const SizedBox(height: 12),
              TextField(
                controller: text,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Digite APAGAR'),
                onChanged: (_) => setLocal(() {}),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error,
                foregroundColor: Theme.of(ctx).colorScheme.onError,
              ),
              onPressed: text.text.trim().toUpperCase() == 'APAGAR'
                  ? () => Navigator.pop(ctx, true)
                  : null,
              child: const Text('Apagar tudo'),
            ),
          ],
        ),
      ),
    );
    text.dispose();
    if (ok != true) return;
    await ref.read(repositoryProvider).deleteAllData();
    messenger.showSnackBar(
      const SnackBar(content: Text('Todos os dados foram apagados.')),
    );
  }

  /// RF-12: valida o arquivo inteiro e mostra o conteúdo antes de substituir.
  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
      withData: true,
    );
    final bytes = picked?.files.single.bytes;
    if (bytes == null) return;

    final (BackupManifest, BackupData) decoded;
    try {
      decoded = BackupCodec.decode(utf8.decode(bytes));
    } on BackupException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      return;
    } on FormatException {
      messenger.showSnackBar(
        const SnackBar(content: Text('O arquivo não é um backup válido.')),
      );
      return;
    }

    final (manifest, data) = decoded;
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restaurar este backup?'),
        content: Text(
          'Criado em ${CsvExporter.formatLocal(manifest.createdAt)}\n'
          '${manifest.counters} contadores · ${manifest.sessions} sessões · '
          '${manifest.events} eventos\n\n'
          'Todos os dados atuais serão substituídos. Se quiser guardá-los, '
          'faça um backup antes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Substituir'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(repositoryProvider).replaceAll(data);
    messenger.showSnackBar(
      const SnackBar(content: Text('Backup restaurado.')),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
        child: Text(
          title,
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(color: Theme.of(context).colorScheme.primary),
        ),
      );
}

/// Escolha da cor de destaque. Só a cor grátis é livre; as outras abrem a
/// tela Pro para quem ainda não comprou.
class _AccentPicker extends StatelessWidget {
  const _AccentPicker({
    required this.selected,
    required this.isPro,
    required this.onPick,
    required this.onLocked,
  });

  final ThemeAccent selected;
  final bool isPro;
  final ValueChanged<ThemeAccent> onPick;
  final VoidCallback onLocked;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final a in ThemeAccent.values)
            Semantics(
              button: true,
              selected: a == selected,
              label: a.isFree || isPro
                  ? a.label
                  : '${a.label}, exclusiva do Pro',
              child: InkResponse(
                radius: 28,
                onTap: a.isFree || isPro ? () => onPick(a) : onLocked,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Color(a.argb),
                    shape: BoxShape.circle,
                    border: a == selected
                        ? Border.all(
                            color: Theme.of(context).colorScheme.onSurface,
                            width: 3,
                          )
                        : null,
                  ),
                  child: Icon(
                    a == selected
                        ? Icons.check
                        : (a.isFree || isPro ? null : Icons.lock_outline),
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
