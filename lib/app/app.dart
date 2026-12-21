import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/app_settings.dart';
import '../features/home/home_screen.dart';
import '../features/welcome/welcome_screen.dart';
import 'providers.dart';

class ContadorFacilApp extends ConsumerWidget {
  const ContadorFacilApp({super.key});

  static const _seed = Color(0xFF00897B);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(proSyncProvider);
    final theme = ref.watch(currentSettingsProvider).theme;
    return MaterialApp(
      title: 'Contador Fácil',
      debugShowCheckedModeBanner: false,
      themeMode: switch (theme) {
        ThemePreference.system => ThemeMode.system,
        ThemePreference.light => ThemeMode.light,
        ThemePreference.dark => ThemeMode.dark,
      },
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: _seed),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _seed,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: ref.watch(settingsProvider).when(
            loading: () => const Scaffold(body: SizedBox.shrink()),
            error: (_, __) => const HomeScreen(),
            data: (s) => s.welcomeSeen ? const HomeScreen() : const WelcomeScreen(),
          ),
    );
  }
}
