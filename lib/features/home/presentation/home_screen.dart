import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:expensesapp/app/theme/app_colors.dart';
import 'package:expensesapp/app/theme/app_typography.dart';
import 'package:expensesapp/core/constants/app_spacing.dart';
import 'package:expensesapp/core/utils/currency_formatter.dart';
import 'package:expensesapp/core/utils/date_formatter.dart';
import 'package:expensesapp/features/transactions/application/spending_analytics.dart';
import 'package:expensesapp/features/transactions/application/transaction_providers.dart';
import 'package:expensesapp/features/transactions/domain/category_model.dart';
import 'package:expensesapp/features/transactions/presentation/transaction_form_sheet.dart';
import 'package:expensesapp/features/transactions/presentation/transaction_tile.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(transactionsStreamProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final now = DateTime.now();

    ref.listen<String?>(pendingOpenReferenceIdProvider, (prev, next) {
      if (next == null) return;
      final txs = ref.read(transactionsStreamProvider).value ?? [];
      final match = txs.where((t) => t.referenceId == next).firstOrNull;
      if (match != null) {
        ref.read(pendingOpenReferenceIdProvider.notifier).setReferenceId(null);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            TransactionFormSheet.show(context, existing: match);
          }
        });
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_greeting(), style: Theme.of(context).textTheme.headlineMedium),
            Text(
              DateFormatter.monthYear(now),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => context.go('/settings'),
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Settings',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => TransactionFormSheet.show(context),
        tooltip: 'Add transaction',
        child: const Icon(Icons.add_rounded),
      ),
      body: transactionsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading data: $err')),
        data: (transactions) {
          final categories = categoriesAsync.value ?? <ExpenseCategory>[];
          final categoryMap = {for (final c in categories) c.id: c};

          if (transactions.isEmpty) {
            return _EmptyHomeState(
              onAddTap: () => TransactionFormSheet.show(context),
            );
          }

          final summary = SpendingAnalytics.computeMonthlySummary(
            transactions: transactions,
            categories: categories,
            month: now,
          );
          final uncategorizedCount =
              transactions.where((t) => t.needsCategorization).length;
          final recent = transactions.take(5).toList();

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(transactionsStreamProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                96,
              ),
              children: [
                _MonthlySpendingCard(summary: summary),
                if (uncategorizedCount > 0) ...[
                  const SizedBox(height: AppSpacing.md),
                  _UncategorizedBanner(
                    count: uncategorizedCount,
                    onTap: () => context.go('/activity'),
                  ),
                ],
                if (summary.topCategory != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  _CategoryBreakdownCard(summary: summary),
                ],
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recent transactions',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    TextButton(
                      onPressed: () => context.go('/activity'),
                      child: const Text('View all'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Card(
                  child: Column(
                    children: [
                      for (int i = 0; i < recent.length; i++) ...[
                        TransactionTile(
                          transaction: recent[i],
                          category: categoryMap[recent[i].categoryId],
                          onTap: () => TransactionFormSheet.show(
                            context,
                            existing: recent[i],
                          ),
                        ),
                        if (i < recent.length - 1) const Divider(height: 1),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MonthlySpendingCard extends StatelessWidget {
  final MonthlySummary summary;

  const _MonthlySpendingCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = summary.percentChangeFromPrevious;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Personal spending this month',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              CurrencyFormatter.formatPaise(summary.totalPersonalSpendingPaise),
              style: theme.textTheme.displayLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                if (pct != null) ...[
                  _StatPill(
                    label:
                        '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)}% vs last mo',
                    color: pct > 0 ? AppColors.expense : AppColors.income,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                _StatPill(
                  label: '${summary.transactionCount} txns',
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
                const SizedBox(width: AppSpacing.sm),
                _StatPill(
                  label:
                      '${CurrencyFormatter.formatPaise(summary.averageDailyPaise)}/day',
                  color: AppColors.primary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final Color color;

  const _StatPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Text(
        label,
        style: AppTypography.labelSmall.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _UncategorizedBanner extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const _UncategorizedBanner({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 4,
        ),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.label_important_outline_rounded,
              color: AppColors.warning,
              size: 20,
            ),
            const SizedBox(width: AppSpacing.sm + 4),
            Expanded(
              child: Text(
                '$count ${count == 1 ? 'transaction needs' : 'transactions need'} categorization',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.warning,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.warning,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryBreakdownCard extends StatelessWidget {
  final MonthlySummary summary;

  const _CategoryBreakdownCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final top = summary.topCategory!;
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Top category', style: theme.textTheme.bodyMedium),
                Text(
                  '${top.percentage.toStringAsFixed(0)}% of spend',
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(top.category.name, style: theme.textTheme.titleMedium),
                Text(
                  CurrencyFormatter.formatPaise(top.totalPaise),
                  style: AppTypography.amount,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 8,
                child: Row(
                  children: summary.categoryBreakdown.map((item) {
                    return Expanded(
                      flex: (item.percentage * 10).round().clamp(1, 1000),
                      child: Container(
                        color: Color(item.category.colorValue),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHomeState extends StatelessWidget {
  final VoidCallback onAddTap;

  const _EmptyHomeState({required this.onAddTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              size: 48,
              color: theme.colorScheme.primary.withValues(alpha: 0.7),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'No transactions yet',
              style: theme.textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Transactions will appear here automatically once notification monitoring is enabled, or you can add one manually.',
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: onAddTap,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Transaction'),
            ),
          ],
        ),
      ),
    );
  }
}
