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

  Future<void> _showBudgetDialog(
    BuildContext context,
    WidgetRef ref,
    int? currentPaise,
  ) async {
    final controller = TextEditingController(
      text: currentPaise != null ? (currentPaise / 100).toStringAsFixed(0) : '',
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Monthly Budget'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Budget amount (₹)',
            prefixText: '₹ ',
            hintText: 'e.g. 15000',
          ),
        ),
        actions: [
          if (currentPaise != null)
            TextButton(
              onPressed: () {
                controller.clear();
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Remove'),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true) {
      final paise = CurrencyFormatter.parseRupeesToPaise(controller.text);
      await ref.read(transactionRepositoryProvider).setMonthlyBudgetPaise(paise);
    }
  }

  Future<void> _deleteWithUndo(
    BuildContext context,
    WidgetRef ref,
    dynamic tx,
  ) async {
    final repo = ref.read(transactionRepositoryProvider);
    await repo.deleteTransaction(tx.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Deleted ${tx.merchant}'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => repo.upsertTransaction(tx),
        ),
      ),
    );
  }

  Future<void> _showQuickActions(
    BuildContext context,
    WidgetRef ref,
    dynamic tx,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit transaction'),
              onTap: () {
                Navigator.of(ctx).pop();
                TransactionFormSheet.show(context, existing: tx);
              },
            ),
            if (tx.isShared && tx.pendingReimbursementPaise > 0)
              ListTile(
                leading: const Icon(
                  Icons.check_circle_outline_rounded,
                  color: AppColors.income,
                ),
                title: const Text('Mark as reimbursed'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await ref.read(transactionRepositoryProvider).upsertTransaction(
                        tx.copyWith(
                          pendingReimbursementPaise: 0,
                          updatedAt: DateTime.now(),
                        ),
                      );
                },
              ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.expense,
              ),
              title: const Text(
                'Delete',
                style: TextStyle(color: AppColors.expense),
              ),
              onTap: () async {
                Navigator.of(ctx).pop();
                await ref
                    .read(transactionRepositoryProvider)
                    .deleteTransaction(tx.id);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(transactionsStreamProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final userName = ref.watch(userNameStreamProvider).value;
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
            Text(
              userName != null && userName.isNotEmpty
                  ? '${_greeting()}, $userName'
                  : _greeting(),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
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
                _MonthlySpendingCard(
                  summary: summary,
                  budgetPaise: ref.watch(monthlyBudgetStreamProvider).value,
                ),
                const SizedBox(height: AppSpacing.md),
                _BudgetAllowanceCard(
                  spentPaise: summary.totalPersonalSpendingPaise,
                  budgetPaise: ref.watch(monthlyBudgetStreamProvider).value,
                  onEditBudget: () => _showBudgetDialog(
                    context,
                    ref,
                    ref.read(monthlyBudgetStreamProvider).value,
                  ),
                ),
                if (uncategorizedCount > 0) ...[
                  const SizedBox(height: AppSpacing.md),
                  _UncategorizedBanner(
                    count: uncategorizedCount,
                    onTap: () => context.go('/activity'),
                  ),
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
                          dailyLimitPaise: () {
                            final b = ref.watch(monthlyBudgetStreamProvider).value;
                            if (b == null || b <= 0) return null;
                            final days = DateTime(now.year, now.month + 1, 0).day;
                            return (b / days).round();
                          }(),
                          onTap: () => TransactionFormSheet.show(
                            context,
                            existing: recent[i],
                          ),
                          onLongPress: () => _showQuickActions(
                            context,
                            ref,
                            recent[i],
                          ),
                          onDelete: () => _deleteWithUndo(
                            context,
                            ref,
                            recent[i],
                          ),
                        ),
                        if (i < recent.length - 1)
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: context.appColors.border,
                          ),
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
  final int? budgetPaise;

  const _MonthlySpendingCard({required this.summary, this.budgetPaise});

  Color _dailyPillColor(Color fallback) {
    if (budgetPaise == null || budgetPaise! <= 0) return fallback;
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final initialDailyPaise = (budgetPaise! / daysInMonth).round();
    if (summary.averageDailyPaise < initialDailyPaise) return AppColors.income;
    if (summary.averageDailyPaise > initialDailyPaise) return AppColors.expense;
    return AppColors.warning;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = summary.percentChangeFromPrevious;

    return Container(
      decoration: BoxDecoration(
        color: context.appColors.surfaceElevated,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(
          color: context.appColors.border,
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Personal spending this month',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    CurrencyFormatter.formatPaise(
                      summary.totalPersonalSpendingPaise,
                    ),
                    style: theme.textTheme.displayLarge,
                  ),
                  if (pct != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    _StatPill(
                      label:
                          '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)}% vs last mo',
                      color: pct > 0 ? AppColors.expense : AppColors.income,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                _StatPill(
                  label: '${summary.transactionCount} txns',
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
                const SizedBox(height: AppSpacing.sm),
                _StatPill(
                  label:
                      '${CurrencyFormatter.formatPaise(summary.averageDailyPaise)}/day',
                  color: _dailyPillColor(theme.colorScheme.onSurface),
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
    final appColors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: appColors.surfaceElevated,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(
          color: color.withValues(alpha: 0.35),
          width: 1,
        ),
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

class _BudgetAllowanceCard extends StatelessWidget {
  final int spentPaise;
  final int? budgetPaise;
  final VoidCallback onEditBudget;

  const _BudgetAllowanceCard({
    required this.spentPaise,
    required this.budgetPaise,
    required this.onEditBudget,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (budgetPaise == null || budgetPaise! <= 0) {
      return Card(
        child: ListTile(
          leading: Icon(Icons.savings_outlined, color: context.appColors.primary),
          title: const Text('Set a monthly budget'),
          subtitle: const Text('See how much you can spend each day'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onEditBudget,
        ),
      );
    }

    final now = DateTime.now();
    final lastDayOfMonth = DateTime(now.year, now.month + 1, 0).day;
    final daysRemaining = (lastDayOfMonth - now.day + 1).clamp(1, 31);
    final remainingPaise = budgetPaise! - spentPaise;
    final isOverBudget = remainingPaise < 0;
    final dailyAllowancePaise =
        isOverBudget ? 0 : (remainingPaise / daysRemaining).round();
    final initialDailyPaise = (budgetPaise! / lastDayOfMonth).round();
    final Color amountColor;
    if (isOverBudget || dailyAllowancePaise < initialDailyPaise) {
      amountColor = AppColors.expense;
    } else if (dailyAllowancePaise > initialDailyPaise) {
      amountColor = AppColors.income;
    } else {
      amountColor = AppColors.warning;
    }
    final progress = (spentPaise / budgetPaise!).clamp(0.0, 1.0);

    return Card(
      child: InkWell(
        onTap: onEditBudget,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Monthly budget', style: theme.textTheme.bodyMedium),
                  Text(
                    '${CurrencyFormatter.formatPaise(spentPaise)} / ${CurrencyFormatter.formatPaise(budgetPaise!)}',
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text.rich(
                isOverBudget
                    ? TextSpan(
                        style: theme.textTheme.titleMedium,
                        children: [
                          const TextSpan(text: 'Over budget by '),
                          TextSpan(
                            text: CurrencyFormatter.formatPaise(-remainingPaise),
                            style: TextStyle(color: amountColor),
                          ),
                        ],
                      )
                    : TextSpan(
                        style: theme.textTheme.titleMedium,
                        children: [
                          const TextSpan(text: 'You can spend '),
                          TextSpan(
                            text: CurrencyFormatter.formatPaise(dailyAllowancePaise),
                            style: TextStyle(color: amountColor),
                          ),
                          const TextSpan(text: '/day'),
                        ],
                      ),
              ),
              const SizedBox(height: 2),
              Text(
                isOverBudget
                    ? '$daysRemaining ${daysRemaining == 1 ? 'day' : 'days'} left this month'
                    : '${CurrencyFormatter.formatPaise(remainingPaise)} left for $daysRemaining ${daysRemaining == 1 ? 'day' : 'days'}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor:
                      theme.colorScheme.onSurface.withValues(alpha: 0.08),
                  color: isOverBudget ? AppColors.expense : context.appColors.primary,
                ),
              ),
            ],
          ),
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
