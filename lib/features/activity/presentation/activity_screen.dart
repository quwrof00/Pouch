import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expensesapp/core/constants/app_spacing.dart';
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
  String? _selectedCategoryId;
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
      if (_selectedCategoryId != null && tx.categoryId != _selectedCategoryId) {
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
              _selectedCategoryId != null ||
              _onlyUncategorized)
            IconButton(
              onPressed: () {
                setState(() {
                  _dateRange = null;
                  _selectedCategoryId = null;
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
                    segments: const [
                      ButtonSegment(
                        value: ActivityTypeFilter.all,
                        label: Text('All'),
                      ),
                      ButtonSegment(
                        value: ActivityTypeFilter.expenses,
                        label: Text('Expenses'),
                      ),
                      ButtonSegment(
                        value: ActivityTypeFilter.income,
                        label: Text('Income'),
                      ),
                    ],
                    selected: {_typeFilter},
                    onSelectionChanged: (val) {
                      setState(() => _typeFilter = val.first);
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 36,
                  child: categoriesAsync.when(
                    data: (categories) => ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        FilterChip(
                          label: const Text('Uncategorized'),
                          selected: _onlyUncategorized,
                          onSelected: (val) =>
                              setState(() => _onlyUncategorized = val),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        for (final cat in categories) ...[
                          FilterChip(
                            label: Text(cat.name),
                            selected: _selectedCategoryId == cat.id,
                            onSelected: (val) {
                              setState(() {
                                _selectedCategoryId = val ? cat.id : null;
                              });
                            },
                          ),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                      ],
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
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
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.sm,
                          ),
                          child: Text(
                            DateFormatter.dayHeader(day),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                        Card(
                          child: Column(
                            children: [
                              for (int i = 0; i < dayTxs.length; i++) ...[
                                TransactionTile(
                                  transaction: dayTxs[i],
                                  category: categoryMap[dayTxs[i].categoryId],
                                  onTap: () => TransactionFormSheet.show(
                                    context,
                                    existing: dayTxs[i],
                                  ),
                                ),
                                if (i < dayTxs.length - 1)
                                  const Divider(height: 1),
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
