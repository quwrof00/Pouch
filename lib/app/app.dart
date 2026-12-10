import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expensesapp/app/router.dart';
import 'package:expensesapp/app/theme/app_theme.dart';
import 'package:expensesapp/features/transactions/application/transaction_providers.dart';

class ExpensesApp extends ConsumerWidget {
  const ExpensesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    ref.watch(notificationEventListenerProvider);

    return MaterialApp.router(
      title: 'Expenses',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      routerConfig: appRouter,
    );
  }
}
