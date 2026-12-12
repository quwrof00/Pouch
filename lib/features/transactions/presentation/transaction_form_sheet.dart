import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:expensesapp/app/theme/app_colors.dart';
import 'package:expensesapp/core/constants/app_spacing.dart';
import 'package:expensesapp/core/utils/currency_formatter.dart';
import 'package:expensesapp/core/utils/date_formatter.dart';
import 'package:expensesapp/features/transactions/application/transaction_providers.dart';
import 'package:expensesapp/features/transactions/domain/transaction_enums.dart';
import 'package:expensesapp/features/transactions/domain/transaction_model.dart';

class TransactionFormSheet extends ConsumerStatefulWidget {
  final TransactionRecord? existing;

  const TransactionFormSheet({super.key, this.existing});

  static Future<void> show(
    BuildContext context, {
    TransactionRecord? existing,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (_) => TransactionFormSheet(existing: existing),
    );
  }

  @override
  ConsumerState<TransactionFormSheet> createState() =>
      _TransactionFormSheetState();
}

class _TransactionFormSheetState extends ConsumerState<TransactionFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late TransactionDirection _direction;
  late TextEditingController _amountController;
  late TextEditingController _merchantController;
  late TextEditingController _noteController;
  late TextEditingController _personalShareController;
  late DateTime _timestamp;
  String? _selectedCategoryId;
  bool _isShared = false;
  bool _isSaving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final tx = widget.existing;
    _direction = tx?.direction ?? TransactionDirection.debit;
    _amountController = TextEditingController(
      text: tx != null ? (tx.totalAmountPaise / 100).toStringAsFixed(2) : '',
    );
    _merchantController = TextEditingController(text: tx?.merchant ?? '');
    _noteController = TextEditingController(text: tx?.note ?? '');
    _personalShareController = TextEditingController(
      text: tx != null && tx.isShared
          ? (tx.personalSharePaise / 100).toStringAsFixed(2)
          : '',
    );
    _timestamp = tx?.timestamp ?? DateTime.now();
    _selectedCategoryId = tx?.categoryId ?? 'food';
    _isShared = tx?.isShared ?? false;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    _noteController.dispose();
    _personalShareController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _timestamp,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_timestamp),
    );
    if (time == null || !mounted) return;

    setState(() {
      _timestamp = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final totalPaise =
        CurrencyFormatter.parseRupeesToPaise(_amountController.text);
    if (totalPaise == null || totalPaise <= 0) return;

    int personalPaise = totalPaise;
    int pendingReimbursement = 0;

    if (_isShared && _direction == TransactionDirection.debit) {
      final parsedShare = CurrencyFormatter.parseRupeesToPaise(
        _personalShareController.text,
      );
      if (parsedShare == null || parsedShare <= 0 || parsedShare > totalPaise) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Personal share must be between ₹1 and total amount.'),
          ),
        );
        return;
      }
      personalPaise = parsedShare;
      pendingReimbursement = totalPaise - personalPaise;
    }

    setState(() => _isSaving = true);
    final now = DateTime.now();
    final repo = ref.read(transactionRepositoryProvider);

    final record = TransactionRecord(
      id: widget.existing?.id ?? const Uuid().v4(),
      amountPaise: personalPaise,
      currency: widget.existing?.currency ?? 'INR',
      merchant: _merchantController.text.trim(),
      categoryId: _selectedCategoryId,
      note: _noteController.text.trim().isEmpty
          ? null
          : _noteController.text.trim(),
      direction: _direction,
      timestamp: _timestamp,
      sourceApp: widget.existing?.sourceApp ?? 'Manual',
      referenceId: widget.existing?.referenceId,
      detectionSource:
          widget.existing?.detectionSource ?? DetectionSource.manual,
      status: _selectedCategoryId == null
          ? TransactionStatus.pendingCategorization
          : TransactionStatus.categorized,
      categorizationStatus: _selectedCategoryId == null
          ? CategorizationStatus.uncategorized
          : CategorizationStatus.categorized,
      isShared: _isShared && _direction == TransactionDirection.debit,
      totalAmountPaise: totalPaise,
      personalSharePaise: personalPaise,
      pendingReimbursementPaise: pendingReimbursement,
      createdAt: widget.existing?.createdAt ?? now,
      updatedAt: now,
    );

    await repo.upsertTransaction(record);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: const Text(
          'This will permanently remove this transaction from your local database.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.expense),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && widget.existing != null) {
      await ref
          .read(transactionRepositoryProvider)
          .deleteTransaction(widget.existing!.id);
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _showSplitDialog() async {
    final original = widget.existing;
    if (original == null) return;

    final totalPaise = original.totalAmountPaise;
    final halfPaise = totalPaise ~/ 2;
    final firstAmountController = TextEditingController(
      text: (halfPaise / 100.0).toStringAsFixed(2),
    );
    final secondMerchantController = TextEditingController(
      text: '${original.merchant} (Split)',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Split Transaction'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Total: ${CurrencyFormatter.formatPaise(totalPaise)}',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: firstAmountController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'First part amount (₹)',
                prefixText: '₹ ',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: secondMerchantController,
              decoration: const InputDecoration(
                labelText: 'Second part label',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Split'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final firstPaise =
        CurrencyFormatter.parseRupeesToPaise(firstAmountController.text);
    if (firstPaise == null || firstPaise <= 0 || firstPaise >= totalPaise) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('First part must be between ₹1 and total amount.'),
        ),
      );
      return;
    }

    final secondPaise = totalPaise - firstPaise;
    final now = DateTime.now();
    final repo = ref.read(transactionRepositoryProvider);

    final firstRecord = original.copyWith(
      amountPaise: firstPaise,
      totalAmountPaise: firstPaise,
      personalSharePaise: firstPaise,
      isShared: false,
      pendingReimbursementPaise: 0,
      updatedAt: now,
    );

    final secondRecord = TransactionRecord(
      id: const Uuid().v4(),
      amountPaise: secondPaise,
      currency: original.currency,
      merchant: secondMerchantController.text.trim().isEmpty
          ? '${original.merchant} (Split)'
          : secondMerchantController.text.trim(),
      categoryId: original.categoryId,
      note: original.note,
      direction: original.direction,
      timestamp: original.timestamp,
      sourceApp: original.sourceApp,
      detectionSource: original.detectionSource,
      status: original.status,
      categorizationStatus: original.categorizationStatus,
      isShared: false,
      totalAmountPaise: secondPaise,
      personalSharePaise: secondPaise,
      pendingReimbursementPaise: 0,
      createdAt: now,
      updatedAt: now,
    );

    await repo.upsertTransaction(firstRecord);
    await repo.upsertTransaction(secondRecord);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _isEditing ? 'Edit Transaction' : 'Add Transaction',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  if (_isEditing)
                    IconButton(
                      onPressed: _confirmDelete,
                      icon: const Icon(Icons.delete_outline_rounded),
                      color: AppColors.expense,
                      tooltip: 'Delete',
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              SegmentedButton<TransactionDirection>(
                segments: const [
                  ButtonSegment(
                    value: TransactionDirection.debit,
                    label: Text('Expense'),
                    icon: Icon(Icons.arrow_upward_rounded, size: 16),
                  ),
                  ButtonSegment(
                    value: TransactionDirection.credit,
                    label: Text('Income'),
                    icon: Icon(Icons.arrow_downward_rounded, size: 16),
                  ),
                ],
                selected: {_direction},
                onSelectionChanged: (val) {
                  setState(() => _direction = val.first);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Amount (₹)',
                  prefixText: '₹ ',
                ),
                validator: (value) {
                  final paise =
                      CurrencyFormatter.parseRupeesToPaise(value ?? '');
                  if (paise == null || paise <= 0) {
                    return 'Enter a valid amount';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _merchantController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Merchant or Person',
                  hintText: 'e.g. Swiggy, Uber, Rahul',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter a merchant or person';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              categoriesAsync.when(
                data: (categories) => DropdownButtonFormField<String>(
                  initialValue: categories.any((c) => c.id == _selectedCategoryId)
                      ? _selectedCategoryId
                      : null,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: categories
                      .map((c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name),
                          ))
                      .toList(),
                  onChanged: (val) =>
                      setState(() => _selectedCategoryId = val),
                ),
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const SizedBox.shrink(),
              ),
              const SizedBox(height: AppSpacing.md),
              InkWell(
                onTap: _pickDateTime,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date & Time',
                    suffixIcon: Icon(Icons.calendar_today_rounded, size: 18),
                  ),
                  child: Text(DateFormatter.shortDateTime(_timestamp)),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'Add context or details',
                ),
                maxLines: 2,
              ),
              if (_direction == TransactionDirection.debit) ...[
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Shared expense'),
                  subtitle: const Text(
                    'Only your personal share counts toward monthly spending',
                  ),
                  value: _isShared,
                  onChanged: (val) => setState(() => _isShared = val),
                ),
                if (_isShared) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _personalShareController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Your Personal Share (₹)',
                      prefixText: '₹ ',
                    ),
                  ),
                  if (_isEditing &&
                      widget.existing!.pendingReimbursementPaise > 0) ...[
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final updated = widget.existing!.copyWith(
                          pendingReimbursementPaise: 0,
                          updatedAt: DateTime.now(),
                        );
                        await ref
                            .read(transactionRepositoryProvider)
                            .upsertTransaction(updated);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      icon: const Icon(
                        Icons.check_circle_outline_rounded,
                        color: AppColors.income,
                      ),
                      label: Text(
                        'Mark as Reimbursed (${CurrencyFormatter.formatPaise(widget.existing!.pendingReimbursementPaise)})',
                      ),
                    ),
                  ],
                ],
              ],
              if (_isEditing) ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: _showSplitDialog,
                  icon: const Icon(Icons.call_split_rounded, size: 18),
                  label: const Text('Split into separate transactions'),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: _isSaving ? null : _save,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                ),
                child: Text(_isEditing ? 'Save Changes' : 'Add Transaction'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
