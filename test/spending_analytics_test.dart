import 'package:flutter_test/flutter_test.dart';
import 'package:expensesapp/features/transactions/application/spending_analytics.dart';
import 'package:expensesapp/features/transactions/domain/category_model.dart';
import 'package:expensesapp/features/transactions/domain/transaction_enums.dart';
import 'package:expensesapp/features/transactions/domain/transaction_model.dart';

void main() {
  test('Monthly spending uses personal share for shared expenses', () {
    final now = DateTime(2026, 12, 10, 12, 0);
    final categories = [
      const ExpenseCategory(
        id: 'food',
        name: 'Food',
        iconName: 'restaurant',
        colorValue: 0xFF5B8DEF,
      ),
    ];

    final transactions = [
      TransactionRecord(
        id: '1',
        amountPaise: 30000,
        merchant: 'Shared Dinner',
        categoryId: 'food',
        direction: TransactionDirection.debit,
        timestamp: now,
        isShared: true,
        totalAmountPaise: 90000, // ₹900 total
        personalSharePaise: 30000, // ₹300 personal share
        pendingReimbursementPaise: 60000,
        createdAt: now,
        updatedAt: now,
      ),
      TransactionRecord(
        id: '2',
        amountPaise: 50000,
        merchant: 'Salary',
        direction: TransactionDirection.credit,
        timestamp: now,
        totalAmountPaise: 50000,
        personalSharePaise: 50000,
        createdAt: now,
        updatedAt: now,
      ),
    ];

    final summary = SpendingAnalytics.computeMonthlySummary(
      transactions: transactions,
      categories: categories,
      month: now,
    );

    expect(summary.totalPersonalSpendingPaise, 30000);
    expect(summary.transactionCount, 1);
    expect(summary.topCategory?.category.id, 'food');
    expect(summary.topCategory?.percentage, 100.0);
  });
}
