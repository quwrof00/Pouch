import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expensesapp/app/theme/app_colors.dart';
import 'package:expensesapp/core/constants/app_spacing.dart';
import 'package:expensesapp/core/utils/currency_formatter.dart';
import 'package:expensesapp/core/utils/date_formatter.dart';
import 'package:expensesapp/features/transactions/application/transaction_providers.dart';
import 'package:expensesapp/features/transactions/domain/category_model.dart';
import 'package:expensesapp/features/transactions/domain/transaction_enums.dart';
import 'package:expensesapp/features/transactions/domain/transaction_model.dart';
import 'package:expensesapp/features/transactions/presentation/transaction_form_sheet.dart';
import 'package:expensesapp/features/transactions/presentation/transaction_tile.dart';

enum ActivityTypeFilter { all, expenses, income }

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  String _searchQuery = '';
  ActivityTypeFilter _typeFilter = ActivityTypeFilter.all;
  final Set<String> _selectedCategoryIds = {};
  bool _onlyUncategorized = false;
  DateTimeRange? _dateRange;

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now.add(const Duration(days: 1)),
      initialDateRange: _dateRange,
    );
    if (picked != null) {
      setState(() => _dateRange = picked);
    }
  }

  Future<void> _deleteWithUndo(TransactionRecord tx) async {
    final repo = ref.read(transactionRepositoryProvider);
    await repo.deleteTransaction(tx.id);
    if (!mounted) return;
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

  Future<void> _showQuickActions(TransactionRecord tx) async {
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

  Future<void> _pickCategories(List<ExpenseCategory> categories) async {
    final temp = Set<String>.from(_selectedCategoryIds);
    final applied = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Filter Categories'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final cat in categories)
                  CheckboxListTile(
                    value: temp.contains(cat.id),
                    title: Text(cat.name),
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    secondary: categories.length > 1
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () async {
                              await ref
                                  .read(transactionRepositoryProvider)
                                  .deleteCategory(cat.id);
                              temp.remove(cat.id);
                              _selectedCategoryIds.remove(cat.id);
                              if (ctx.mounted) Navigator.of(ctx).pop(false);
                            },
                          )
                        : null,
                    onChanged: (checked) {
                      setDialogState(() {
                        if (checked == true) {
                          temp.add(cat.id);
                        } else {
                          temp.remove(cat.id);
                        }
                      });
                    },
                  ),
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () => _addCustomCategory(ctx),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('New'),
            ),
            TextButton(
              onPressed: () {
                setDialogState(() => temp.clear());
              },
              child: const Text('Clear'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );

    if (applied == true) {
      setState(() {
        _selectedCategoryIds
          ..clear()
          ..addAll(temp);
      });
    }
  }

  Future<void> _addCustomCategory(BuildContext parentCtx) async {
    final controller = TextEditingController();
    final added = await showDialog<bool>(
      context: parentCtx,
      builder: (ctx) => AlertDialog(
        title: const Text('New Category'),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Category name',
            hintText: 'e.g. Gym, Gifts',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (added == true && controller.text.trim().isNotEmpty) {
      final ok = await ref
          .read(transactionRepositoryProvider)
          .addCategory(controller.text);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Category already exists or max limit (15) reached.'),
          ),
        );
      }
      if (parentCtx.mounted) Navigator.of(parentCtx).pop(false);
    }
  }

  List<TransactionRecord> _applyFilters(List<TransactionRecord> input) {
    return input.where((tx) {
      if (_typeFilter == ActivityTypeFilter.expenses &&
          tx.direction != TransactionDirection.debit) {
        return false;
      }
      if (_typeFilter == ActivityTypeFilter.income &&
          tx.direction != TransactionDirection.credit) {
        return false;
      }
      if (_onlyUncategorized && !tx.needsCategorization) {
        return false;
      }
      if (_selectedCategoryIds.isNotEmpty &&
          !_selectedCategoryIds.contains(tx.categoryId)) {
        return false;
      }
      if (_dateRange != null) {
        final start = DateTime(
          _dateRange!.start.year,
          _dateRange!.start.month,
          _dateRange!.start.day,
        );
        final end = DateTime(
          _dateRange!.end.year,
          _dateRange!.end.month,
          _dateRange!.end.day,
          23,
          59,
          59,
        );
        if (tx.timestamp.isBefore(start) || tx.timestamp.isAfter(end)) {
          return false;
        }
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchMerchant = tx.merchant.toLowerCase().contains(q);
        final matchNote = (tx.note ?? '').toLowerCase().contains(q);
        if (!matchMerchant && !matchNote) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(transactionsStreamProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity'),
        actions: [
          IconButton(
            onPressed: _pickDateRange,
            icon: Icon(
              _dateRange == null
                  ? Icons.date_range_rounded
                  : Icons.event_available_rounded,
            ),
            tooltip: 'Filter by date range',
          ),
          if (_dateRange != null ||
              _selectedCategoryIds.isNotEmpty ||
              _onlyUncategorized)
            IconButton(
              onPressed: () {
                setState(() {
                  _dateRange = null;
                  _selectedCategoryIds.clear();
                  _onlyUncategorized = false;
                });
              },
              icon: const Icon(Icons.filter_alt_off_rounded),
              tooltip: 'Clear filters',
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => TransactionFormSheet.show(context),
        tooltip: 'Add transaction',
        child: const Icon(Icons.add_rounded),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search merchant or note...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val.trim()),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ActivityTypeFilter>(
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    segments: const [
                      ButtonSegment(
                        value: ActivityTypeFilter.all,
                        label: Text('All', maxLines: 1, softWrap: false),
                      ),
                      ButtonSegment(
                        value: ActivityTypeFilter.expenses,
                        label: Text('Expenses', maxLines: 1, softWrap: false),
                      ),
                      ButtonSegment(
                        value: ActivityTypeFilter.income,
                        label: Text('Income', maxLines: 1, softWrap: false),
                      ),
                    ],
                    selected: {_typeFilter},
                    onSelectionChanged: (val) {
                      setState(() => _typeFilter = val.first);
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    FilterChip(
                      label: const Text('Uncategorized'),
                      selected: _onlyUncategorized,
                      onSelected: (val) =>
                          setState(() => _onlyUncategorized = val),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: categoriesAsync.when(
                        data: (categories) {
                          final label = _selectedCategoryIds.isEmpty
                              ? 'All categories'
                              : _selectedCategoryIds.length == 1
                                  ? (categories
                                          .where((c) =>
                                              c.id ==
                                              _selectedCategoryIds.first)
                                          .firstOrNull
                                          ?.name ??
                                      '1 category')
                                  : '${_selectedCategoryIds.length} categories';
                          return InkWell(
                            onTap: () => _pickCategories(categories),
                            borderRadius: BorderRadius.circular(12),
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                suffixIcon: Icon(Icons.arrow_drop_down_rounded),
                              ),
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          );
                        },
                        loading: () => const SizedBox.shrink(),
                        error: (_, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: transactionsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
              data: (all) {
                final filtered = _applyFilters(all);
                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Text(
                        all.isEmpty
                            ? 'No transactions recorded yet.'
                            : 'No transactions match your filters.',
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                final categories = categoriesAsync.value ?? <ExpenseCategory>[];
                final categoryMap = {for (final c in categories) c.id: c};

                // Group by date
                final Map<DateTime, List<TransactionRecord>> grouped = {};
                for (final tx in filtered) {
                  final day = DateTime(
                    tx.timestamp.year,
                    tx.timestamp.month,
                    tx.timestamp.day,
                  );
                  grouped.putIfAbsent(day, () => []).add(tx);
                }
                final days = grouped.keys.toList()
                  ..sort((a, b) => b.compareTo(a));

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    96,
                  ),
                  itemCount: days.length,
                  itemBuilder: (context, index) {
                    final day = days[index];
                    final dayTxs = grouped[day]!;
                    final daySpentPaise = dayTxs
                        .where((t) =>
                            t.direction == TransactionDirection.debit &&
                            t.status != TransactionStatus.ignored)
                        .fold<int>(0, (sum, t) => sum + t.effectivePersonalPaise);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.sm,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                DateFormatter.dayHeader(day),
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                              Text(
                                CurrencyFormatter.formatPaise(daySpentPaise),
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                        Card(
                          child: Column(
                            children: [
                              for (int i = 0; i < dayTxs.length; i++) ...[
                                TransactionTile(
                                  transaction: dayTxs[i],
                                  category: categoryMap[dayTxs[i].categoryId],
                                  dailyLimitPaise: () {
                                    final b = ref.watch(monthlyBudgetStreamProvider).value;
                                    if (b == null || b <= 0) return null;
                                    final now = DateTime.now();
                                    final days = DateTime(now.year, now.month + 1, 0).day;
                                    return (b / days).round();
                                  }(),
                                  onTap: () => TransactionFormSheet.show(
                                    context,
                                    existing: dayTxs[i],
                                  ),
                                  onLongPress: () => _showQuickActions(
                                    dayTxs[i],
                                  ),
                                  onDelete: () => _deleteWithUndo(dayTxs[i]),
                                ),
                                if (i < dayTxs.length - 1)
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: context.appColors.border,
                                  ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
