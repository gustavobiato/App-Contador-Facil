import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/app_settings.dart';
import '../features/home/home_screen.dart';
import '../features/welcome/welcome_screen.dart';
import 'providers.dart';

class ContadorFacilApp extends ConsumerWidget {
  const ContadorFacilApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(proSyncProvider);
    ref.watch(proRecheckProvider);
    final settings = ref.watch(currentSettingsProvider);
    final theme = settings.theme;
    final seed = Color(
      settings.accent.forPlan(isPro: ref.watch(isProProvider)).argb,
    );
    return MaterialApp(
      title: 'Contador Fácil',
      debugShowCheckedModeBanner: false,
      themeMode: switch (theme) {
        ThemePreference.system => ThemeMode.system,
        ThemePreference.light => ThemeMode.light,
        ThemePreference.dark => ThemeMode.dark,
      },
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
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
