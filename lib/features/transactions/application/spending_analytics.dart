import 'package:expensesapp/features/transactions/domain/category_model.dart';
import 'package:expensesapp/features/transactions/domain/transaction_enums.dart';
import 'package:expensesapp/features/transactions/domain/transaction_model.dart';

class CategorySpend {
  final ExpenseCategory category;
  final int totalPaise;
  final double percentage;

  const CategorySpend({
    required this.category,
    required this.totalPaise,
    required this.percentage,
  });
}

class DailySpend {
  final DateTime date;
  final int totalPaise;

  const DailySpend({required this.date, required this.totalPaise});
}

class MonthlySummary {
  final int totalPersonalSpendingPaise;
  final int previousMonthSpendingPaise;
  final double? percentChangeFromPrevious;
  final int transactionCount;
  final int averageDailyPaise;
  final List<CategorySpend> categoryBreakdown;
  final CategorySpend? topCategory;
  final DailySpend? highestSpendingDay;

  const MonthlySummary({
    required this.totalPersonalSpendingPaise,
    required this.previousMonthSpendingPaise,
    required this.percentChangeFromPrevious,
    required this.transactionCount,
    required this.averageDailyPaise,
    required this.categoryBreakdown,
    required this.topCategory,
    required this.highestSpendingDay,
  });
}

class SpendingAnalytics {
  SpendingAnalytics._();

  static MonthlySummary computeMonthlySummary({
    required List<TransactionRecord> transactions,
    required List<ExpenseCategory> categories,
    required DateTime month,
  }) {
    final activeDebits = transactions.where((t) =>
        t.direction == TransactionDirection.debit &&
        t.status != TransactionStatus.ignored);

    final currentMonthTx = activeDebits.where((t) =>
        t.timestamp.year == month.year && t.timestamp.month == month.month).toList();

    final prevMonthDate = DateTime(month.year, month.month - 1, 1);
    final prevMonthTx = activeDebits.where((t) =>
        t.timestamp.year == prevMonthDate.year &&
        t.timestamp.month == prevMonthDate.month);

    final totalCurrent = currentMonthTx.fold<int>(
      0,
      (sum, t) => sum + t.effectivePersonalPaise,
    );
    final totalPrev = prevMonthTx.fold<int>(
      0,
      (sum, t) => sum + t.effectivePersonalPaise,
    );

    double? pctChange;
    if (totalPrev > 0) {
      pctChange = ((totalCurrent - totalPrev) / totalPrev) * 100.0;
    }

    final now = DateTime.now();
    final isCurrentMonth = now.year == month.year && now.month == month.month;
    final daysElapsed = isCurrentMonth
        ? now.day.clamp(1, 31)
        : DateTime(month.year, month.month + 1, 0).day;
    final averageDaily =
        daysElapsed > 0 ? (totalCurrent / daysElapsed).round() : 0;

    // Category breakdown
    final categoryMap = {for (final c in categories) c.id: c};
    final fallbackCategory = categoryMap['other'] ??
        const ExpenseCategory(
          id: 'other',
          name: 'Other',
          iconName: 'category',
          colorValue: 0xFF94A3B8,
        );

    final Map<String, int> byCategory = {};
    for (final tx in currentMonthTx) {
      final catId = tx.categoryId ?? 'other';
      byCategory[catId] = (byCategory[catId] ?? 0) + tx.effectivePersonalPaise;
    }

    final breakdown = byCategory.entries.map((entry) {
      final cat = categoryMap[entry.key] ?? fallbackCategory;
      final pct = totalCurrent > 0 ? (entry.value / totalCurrent) * 100.0 : 0.0;
      return CategorySpend(
        category: cat,
        totalPaise: entry.value,
        percentage: pct,
      );
    }).toList()
      ..sort((a, b) => b.totalPaise.compareTo(a.totalPaise));

    // Highest spending day
    final Map<DateTime, int> byDay = {};
    for (final tx in currentMonthTx) {
      final day = DateTime(tx.timestamp.year, tx.timestamp.month, tx.timestamp.day);
      byDay[day] = (byDay[day] ?? 0) + tx.effectivePersonalPaise;
    }

    DailySpend? highestDay;
    if (byDay.isNotEmpty) {
      final top = byDay.entries.reduce((a, b) => a.value >= b.value ? a : b);
      highestDay = DailySpend(date: top.key, totalPaise: top.value);
    }

    return MonthlySummary(
      totalPersonalSpendingPaise: totalCurrent,
      previousMonthSpendingPaise: totalPrev,
      percentChangeFromPrevious: pctChange,
      transactionCount: currentMonthTx.length,
      averageDailyPaise: averageDaily,
      categoryBreakdown: breakdown,
      topCategory: breakdown.isNotEmpty ? breakdown.first : null,
      highestSpendingDay: highestDay,
    );
  }

  /// Returns daily spending totals for the last [days] days (oldest to newest).
  static List<DailySpend> computeRecentDailySpend({
    required List<TransactionRecord> transactions,
    int days = 7,
  }) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final activeDebits = transactions.where((t) =>
        t.direction == TransactionDirection.debit &&
        t.status != TransactionStatus.ignored);

    final Map<DateTime, int> totals = {};
    for (int i = days - 1; i >= 0; i--) {
      totals[today.subtract(Duration(days: i))] = 0;
    }

    for (final tx in activeDebits) {
      final day = DateTime(tx.timestamp.year, tx.timestamp.month, tx.timestamp.day);
      if (totals.containsKey(day)) {
        totals[day] = (totals[day] ?? 0) + tx.effectivePersonalPaise;
      }
    }

    return totals.entries
        .map((e) => DailySpend(date: e.key, totalPaise: e.value))
        .toList();
  }
}
