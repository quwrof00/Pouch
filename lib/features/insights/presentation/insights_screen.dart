import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:expensesapp/app/theme/app_colors.dart';
import 'package:expensesapp/app/theme/app_typography.dart';
import 'package:expensesapp/core/constants/app_spacing.dart';
import 'package:expensesapp/core/utils/currency_formatter.dart';
import 'package:expensesapp/core/utils/date_formatter.dart';
import 'package:expensesapp/features/transactions/application/spending_analytics.dart';
import 'package:expensesapp/features/transactions/application/transaction_providers.dart';
import 'package:expensesapp/features/transactions/domain/category_model.dart';
import 'package:expensesapp/features/transactions/domain/transaction_enums.dart';
import 'package:expensesapp/features/transactions/domain/transaction_model.dart';

class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(transactionsStreamProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body: transactionsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (transactions) {
          final categories = categoriesAsync.value ?? <ExpenseCategory>[];
          final summary = SpendingAnalytics.computeMonthlySummary(
            transactions: transactions,
            categories: categories,
            month: now,
          );
          final recentDaily = SpendingAnalytics.computeRecentDailySpend(
            transactions: transactions,
            days: 7,
          );

          if (summary.transactionCount == 0) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.insights_rounded,
                      size: 48,
                      color: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.7),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Not enough data yet',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Add some expenses this month to see spending trends and category breakdowns.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      title: 'Avg daily spend',
                      value: CurrencyFormatter.formatPaise(
                        summary.averageDailyPaise,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: _MetricCard(
                      title: 'vs Last month',
                      value: summary.percentChangeFromPrevious == null
                          ? '—'
                          : '${summary.percentChangeFromPrevious! >= 0 ? '+' : ''}${summary.percentChangeFromPrevious!.toStringAsFixed(1)}%',
                      valueColor: summary.percentChangeFromPrevious == null
                          ? null
                          : (summary.percentChangeFromPrevious! > 0
                              ? AppColors.expense
                              : AppColors.income),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      title: 'Top category',
                      value: summary.topCategory?.category.name ?? '—',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: _MetricCard(
                      title: 'Highest day',
                      value: summary.highestSpendingDay == null
                          ? '—'
                          : CurrencyFormatter.formatPaise(
                              summary.highestSpendingDay!.totalPaise,
                            ),
                      subtitle: summary.highestSpendingDay == null
                          ? null
                          : DateFormatter.dayHeader(
                              summary.highestSpendingDay!.date,
                            ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _MonthlyComparisonCard(transactions: transactions),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Last 7 days',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  child: SizedBox(
                    height: 180,
                    child: _WeeklyBarChart(dailyData: recentDaily),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Category breakdown',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 180,
                        child: PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 42,
                            sections: summary.categoryBreakdown.map((item) {
                              return PieChartSectionData(
                                value: item.totalPaise.toDouble(),
                                color: Color(item.category.colorValue),
                                radius: 28,
                                showTitle: false,
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      for (final item in summary.categoryBreakdown) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: Color(item.category.colorValue),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  item.category.name,
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                              ),
                              Text(
                                '${item.percentage.toStringAsFixed(0)}%',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Text(
                                CurrencyFormatter.formatPaise(item.totalPaise),
                                style: AppTypography.amount,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MonthlyComparisonCard extends StatefulWidget {
  final List<TransactionRecord> transactions;

  const _MonthlyComparisonCard({required this.transactions});

  @override
  State<_MonthlyComparisonCard> createState() => _MonthlyComparisonCardState();
}

class _MonthlyComparisonCardState extends State<_MonthlyComparisonCard> {
  late DateTime _monthA;
  late DateTime _monthB;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _monthA = DateTime(now.year, now.month, 1);
    _monthB = DateTime(now.year, now.month - 1, 1);
  }

  List<DateTime> _availableMonths() {
    final now = DateTime.now();
    final months = <DateTime>{
      for (int i = 0; i < 12; i++) DateTime(now.year, now.month - i, 1),
      for (final tx in widget.transactions)
        DateTime(tx.timestamp.year, tx.timestamp.month, 1),
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    return months;
  }

  int _spendingForMonth(DateTime month) {
    return widget.transactions
        .where((t) =>
            t.direction == TransactionDirection.debit &&
            t.status != TransactionStatus.ignored &&
            t.timestamp.year == month.year &&
            t.timestamp.month == month.month)
        .fold<int>(0, (sum, t) => sum + t.effectivePersonalPaise);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final months = _availableMonths();
    final monthFormat = DateFormat('MMM yyyy');

    final spendA = _spendingForMonth(_monthA);
    final spendB = _spendingForMonth(_monthB);
    final diffPaise = spendA - spendB;
    final pct = spendB > 0 ? ((spendA - spendB) / spendB) * 100.0 : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Monthly comparison', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButton<DateTime>(
                        value: months.contains(_monthA) ? _monthA : months.first,
                        isExpanded: true,
                        underline: const SizedBox.shrink(),
                        items: months
                            .map((m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(monthFormat.format(m)),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _monthA = val);
                        },
                      ),
                      Text(
                        CurrencyFormatter.formatPaise(spendA),
                        style: theme.textTheme.headlineMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButton<DateTime>(
                        value: months.contains(_monthB) ? _monthB : months.first,
                        isExpanded: true,
                        underline: const SizedBox.shrink(),
                        items: months
                            .map((m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(monthFormat.format(m)),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _monthB = val);
                        },
                      ),
                      Text(
                        CurrencyFormatter.formatPaise(spendB),
                        style: theme.textTheme.headlineMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '${diffPaise >= 0 ? '+' : '-'}${CurrencyFormatter.formatPaise(diffPaise.abs())}'
              '${pct != null ? ' (${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)}%)' : ''}'
              ' vs ${monthFormat.format(_monthB)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: diffPaise > 0 ? AppColors.expense : AppColors.income,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String? subtitle;
  final Color? valueColor;

  const _MetricCard({
    required this.title,
    required this.value,
    this.subtitle,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              value,
              style: theme.textTheme.headlineMedium?.copyWith(color: valueColor),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle!, style: theme.textTheme.labelSmall),
            ],
          ],
        ),
      ),
    );
  }
}

class _WeeklyBarChart extends StatelessWidget {
  final List<DailySpend> dailyData;

  const _WeeklyBarChart({required this.dailyData});

  @override
  Widget build(BuildContext context) {
    final maxPaise = dailyData.fold<int>(
      0,
      (max, d) => d.totalPaise > max ? d.totalPaise : max,
    );
    final maxY = maxPaise > 0 ? (maxPaise / 100.0) * 1.2 : 100.0;
    final dayFormat = DateFormat('E');

    return BarChart(
      BarChartData(
        maxY: maxY,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final idx = value.toInt();
                if (idx < 0 || idx >= dailyData.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    dayFormat.format(dailyData[idx].date)[0],
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (int i = 0; i < dailyData.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: dailyData[i].totalPaise / 100.0,
                  color: context.appColors.primary,
                  width: 18,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
