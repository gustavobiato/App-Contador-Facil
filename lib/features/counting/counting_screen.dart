import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/platform_services.dart';
import '../../app/providers.dart';
import '../../app/sharing.dart';
import '../../domain/counting_engine.dart';
import '../../domain/models.dart';
import '../history/history_screen.dart';
import 'counting_controller.dart';

/// Tela de contagem. Proibido qualquer anúncio aqui (RN-10).
class CountingScreen extends ConsumerStatefulWidget {
  const CountingScreen({super.key, required this.counter});
  final Counter counter;

  @override
  ConsumerState<CountingScreen> createState() => _CountingScreenState();
}

class _CountingScreenState extends ConsumerState<CountingScreen> {
  late final CountingController c;
  late final ScreenAwake _awake;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    c = CountingController(
      counter: widget.counter,
      repository: ref.read(repositoryProvider),
      engine: ref.read(engineProvider),
    )..addListener(_onChange);
    c.load();
    _awake = ref.read(screenAwakeProvider);
    if (ref.read(currentSettingsProvider).keepScreenOn) {
      _awake.enable(); // RF-09
    }
  }

  @override
  void dispose() {
    _awake.disable();
    c
      ..removeListener(_onChange)
      ..dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChange() {
    if (!mounted) return;
    final error = c.lastError;
    if (error != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(error),
          duration: const Duration(seconds: 2),
        ));
      c.lastError = null;
    }
    setState(() {});
  }

  Future<void> _count(CountCommand cmd) async {
    if (c.locked) return;
    final ok = await c.send(cmd);
    if (!ok) return;
    if (widget.counter.vibrationEnabled) HapticFeedback.lightImpact();
    if (widget.counter.soundEnabled) SystemSound.play(SystemSoundType.click);
  }

  /// RF-04 (a validar em aparelho, P-02): consome as teclas de volume só com
  /// sessão ativa e tela desbloqueada; fora disso o volume funciona normal.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!c.isActive || c.locked || !ref.read(currentSettingsProvider).volumeKeys) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final isVolume = key == LogicalKeyboardKey.audioVolumeUp ||
        key == LogicalKeyboardKey.audioVolumeDown;
    if (!isVolume) return KeyEventResult.ignored;
    if (event is KeyDownEvent) {
      _count(key == LogicalKeyboardKey.audioVolumeUp
          ? Increment(widget.counter.step)
          : Decrement(widget.counter.step));
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final step = widget.counter.step;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.counter.name),
          actions: [
            IconButton(
              tooltip: c.locked ? 'Desbloquear' : 'Bloquear toques',
              icon: Icon(c.locked ? Icons.lock : Icons.lock_open),
              onPressed: c.ready ? c.toggleLock : null,
            ),
            PopupMenuButton<String>(
              onSelected: _menu,
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'reset',
                  enabled: c.isActive && !c.locked,
                  child: const Text('Zerar…'),
                ),
                const PopupMenuItem(value: 'csv', child: Text('Exportar CSV')),
                const PopupMenuItem(value: 'history', child: Text('Histórico')),
                PopupMenuItem(
                  value: 'end',
                  enabled: !c.isEnded,
                  child: const Text('Encerrar sessão'),
                ),
              ],
            ),
          ],
        ),
        body: !c.ready
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: Column(
                  children: [
                    _StatusBar(controller: c),
                    Expanded(
                      child: Center(
                        child: Semantics(
                          liveRegion: true,
                          label: 'Saldo ${c.balance}',
                          excludeSemantics: true,
                          child: FittedBox(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: Text(
                                '${c.balance}',
                                style: TextStyle(
                                  fontSize: 120,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (c.isEnded)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: FilledButton.icon(
                          onPressed: c.startNew,
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Nova sessão'),
                        ),
                      )
                    else
                      _Controls(
                        enabled: c.isActive && !c.locked,
                        step: step,
                        onIncrement: () => _count(Increment(step)),
                        onDecrement: () => _count(Decrement(step)),
                        onUndo: () => _count(const Undo()),
                        paused: c.isPaused,
                        onPauseResume: () =>
                            c.send(c.isPaused ? const Resume() : const Pause()),
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  Future<void> _menu(String value) async {
    switch (value) {
      case 'reset':
        if (await _confirmReset()) await c.send(const Reset());
      case 'end':
        if (await _confirm('Encerrar sessão?',
            'Uma sessão encerrada fica apenas para consulta.')) {
          await c.send(const EndSession());
        }
      case 'csv':
        final session = c.session;
        if (session == null) return;
        await Sharing.shareSessionCsv(
          counter: widget.counter,
          session: session,
          events: c.events,
        );
      case 'history':
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => HistoryScreen(counter: widget.counter),
        ));
    }
  }

  /// RF-08: confirmação reforçada — exige digitar ZERAR (P-03).
  Future<bool> _confirmReset() async {
    final text = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Zerar contagem?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Saldo atual: ${c.balance}. O valor anterior fica registrado '
                  'e pode ser desfeito.'),
              const SizedBox(height: 12),
              TextField(
                controller: text,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Digite ZERAR'),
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
              onPressed: text.text.trim().toUpperCase() == 'ZERAR'
                  ? () => Navigator.pop(ctx, true)
                  : null,
              child: const Text('Zerar'),
            ),
          ],
        ),
      ),
    );
    text.dispose();
    return ok ?? false;
  }

  Future<bool> _confirm(String title, String body) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.controller});
  final CountingController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final label = c.isEnded
        ? 'Sessão encerrada'
        : c.isPaused
            ? 'Pausada'
            : c.locked
                ? 'Toques bloqueados'
                : 'Contando';
    final icon = c.isEnded
        ? Icons.stop_circle_outlined
        : c.isPaused
            ? Icons.pause_circle_outline
            : c.locked
                ? Icons.lock
                : Icons.fiber_manual_record;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 6),
          Text(label),
          if (c.session?.auditable ?? false) ...[
            const SizedBox(width: 12),
            const Icon(Icons.history, size: 18),
            const SizedBox(width: 4),
            const Text('Auditável'),
          ],
        ],
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.enabled,
    required this.step,
    required this.onIncrement,
    required this.onDecrement,
    required this.onUndo,
    required this.paused,
    required this.onPauseResume,
  });

  final bool enabled;
  final int step;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onUndo;
  final bool paused;
  final VoidCallback onPauseResume;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: enabled ? onUndo : null,
                  icon: const Icon(Icons.undo),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Desfazer'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onPauseResume,
                  icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(paused ? 'Retomar' : 'Pausar'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 180,
            child: Row(
              children: [
                Expanded(
                  flex: 1,
                  child: _BigButton(
                    label: '−$step',
                    semantics: 'Subtrair $step',
                    onPressed: enabled ? onDecrement : null,
                    tonal: true,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: _BigButton(
                    label: '+$step',
                    semantics: 'Somar $step',
                    onPressed: enabled ? onIncrement : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({
    required this.label,
    required this.semantics,
    required this.onPressed,
    this.tonal = false,
  });

  final String label;
  final String semantics;
  final VoidCallback? onPressed;
  final bool tonal;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: 40, fontWeight: FontWeight.w700),
      ),
    );
    // O rótulo falado vai no próprio texto do botão: assim o leitor de tela
    // mantém a ação de toque e o estado (ativo/desativado). O texto encolhe
    // para caber com fonte grande do sistema.
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(label, semanticsLabel: semantics),
    );
    return SizedBox.expand(
      child: tonal
          ? FilledButton.tonal(onPressed: onPressed, style: style, child: text)
          : FilledButton(onPressed: onPressed, style: style, child: text),
    );
  }
}
