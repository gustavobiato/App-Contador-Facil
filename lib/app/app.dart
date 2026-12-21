import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/app_settings.dart';
import '../features/home/home_screen.dart';
import 'providers.dart';

class ContadorFacilApp extends ConsumerWidget {
  const ContadorFacilApp({super.key});

  static const _seed = Color(0xFF00897B);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
      home: const HomeScreen(),
    );
  }
}
