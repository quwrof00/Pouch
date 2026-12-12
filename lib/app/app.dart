import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:expensesapp/app/router.dart';
import 'package:expensesapp/app/theme/app_theme.dart';
import 'package:expensesapp/features/transactions/application/transaction_providers.dart';

class ExpensesApp extends ConsumerStatefulWidget {
  const ExpensesApp({super.key});

  @override
  ConsumerState<ExpensesApp> createState() => _ExpensesAppState();
}

class _ExpensesAppState extends ConsumerState<ExpensesApp> {
  GoRouter? _router;

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final themePreset = ref.watch(themePresetProvider);
    final onboardingAsync = ref.watch(onboardingCompletedStreamProvider);
    ref.watch(notificationEventListenerProvider);

    if (onboardingAsync.isLoading && _router == null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        themeMode: themeMode,
        theme: AppTheme.lightTheme(themePreset),
        darkTheme: AppTheme.darkTheme(themePreset),
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    _router ??= createAppRouter(
      onboardingCompleted: onboardingAsync.value ?? false,
    );

    return MaterialApp.router(
      title: 'Pouch',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.lightTheme(themePreset),
      darkTheme: AppTheme.darkTheme(themePreset),
      routerConfig: _router!,
    );
  }
}
