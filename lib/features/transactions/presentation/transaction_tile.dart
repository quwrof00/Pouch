import 'package:flutter/material.dart';
import 'package:expensesapp/app/theme/app_colors.dart';
import 'package:expensesapp/app/theme/app_typography.dart';
import 'package:expensesapp/core/constants/app_spacing.dart';
import 'package:expensesapp/core/utils/currency_formatter.dart';
import 'package:expensesapp/core/utils/date_formatter.dart';
import 'package:expensesapp/core/widgets/category_icon.dart';
import 'package:expensesapp/features/transactions/domain/category_model.dart';
import 'package:expensesapp/features/transactions/domain/transaction_enums.dart';
import 'package:expensesapp/features/transactions/domain/transaction_model.dart';

class TransactionTile extends StatelessWidget {
  final TransactionRecord transaction;
  final ExpenseCategory? category;
  final int? dailyLimitPaise;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onDelete;

  const TransactionTile({
    super.key,
    required this.transaction,
    this.category,
    this.dailyLimitPaise,
    this.onTap,
    this.onLongPress,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isExpense = transaction.direction == TransactionDirection.debit;
    final needsAttention = transaction.needsCategorization;
    final catColor = needsAttention
        ? AppColors.warning
        : context.appColors.primary;

    final displayPaise = transaction.effectivePersonalPaise;
    final amountPrefix = isExpense ? '-' : '+';
    final amountColor = isExpense
        ? theme.colorScheme.onSurface
        : AppColors.income;

    final isPendingReimbursement =
        transaction.isShared && transaction.pendingReimbursementPaise > 0;
    final exceedsDailyLimit = isExpense &&
        dailyLimitPaise != null &&
        dailyLimitPaise! > 0 &&
        displayPaise > dailyLimitPaise!;

    Color? rowTint;
    if (isPendingReimbursement) {
      rowTint = AppColors.warning.withValues(alpha: 0.22);
    } else if (exceedsDailyLimit) {
      rowTint = AppColors.expense.withValues(alpha: 0.22);
    }

    final tile = InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        decoration: BoxDecoration(
          color: rowTint,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 4,
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: catColor.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              ),
              child: Icon(
                needsAttention
                    ? Icons.help_outline_rounded
                    : categoryIconFromName(category?.iconName ?? 'category'),
                color: needsAttention
                    ? AppColors.warning
                    : theme.colorScheme.onSurface,
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          transaction.merchant,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 15,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (transaction.isShared) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: context.appColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                            border: Border.all(
                              color: context.appColors.primary.withValues(alpha: 0.4),
                              width: 1,
                            ),
                          ),
                          child: Text(
                            'Shared',
                            style: AppTypography.labelSmall.copyWith(
                              color: theme.colorScheme.onSurface,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${needsAttention ? 'Uncategorized' : (category?.name ?? 'Other')} • ${DateFormatter.shortDateTime(transaction.timestamp)}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: needsAttention ? AppColors.warning : null,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$amountPrefix${CurrencyFormatter.formatPaise(displayPaise)}',
                  style: AppTypography.amount.copyWith(color: amountColor),
                ),
                if (transaction.isShared &&
                    transaction.totalAmountPaise !=
                        transaction.personalSharePaise)
                  Text(
                    'of ${CurrencyFormatter.formatPaise(transaction.totalAmountPaise)}',
                    style: theme.textTheme.labelSmall,
                  ),
              ],
            ),
          ],
        ),
      ),
    );

    if (onDelete == null) return tile;

    return Dismissible(
      key: ValueKey('tx_${transaction.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.expense.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          color: AppColors.expense,
        ),
      ),
      onDismissed: (_) => onDelete!(),
      child: tile,
    );
  }
}
