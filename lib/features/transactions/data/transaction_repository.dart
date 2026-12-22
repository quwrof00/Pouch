import 'package:drift/drift.dart';
import 'package:expensesapp/core/database/app_database.dart';
import 'package:expensesapp/features/transactions/domain/category_model.dart';
import 'package:expensesapp/features/transactions/domain/transaction_enums.dart';
import 'package:expensesapp/features/transactions/domain/transaction_model.dart';

class TransactionRepository {
  final AppDatabase _db;

  TransactionRepository(this._db);

  Stream<List<TransactionRecord>> watchAllTransactions() {
    final query = _db.select(_db.transactions)
      ..orderBy([(t) => OrderingTerm.desc(t.timestamp)]);
    return query.watch().map((rows) => rows.map(_mapTransaction).toList());
  }

  Stream<List<ExpenseCategory>> watchCategories() {
    final query = _db.select(_db.categories)
      ..orderBy([(c) => OrderingTerm.asc(c.sortOrder)]);
    return query.watch().map((rows) => rows.map(_mapCategory).toList());
  }

  Future<bool> addCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    final existing = await _db.select(_db.categories).get();
    if (existing.length >= 15) return false;
    final duplicate = existing.any(
      (c) => c.name.toLowerCase() == trimmed.toLowerCase(),
    );
    if (duplicate) return false;

    final id = trimmed.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    await _db.into(_db.categories).insertOnConflictUpdate(
          CategoriesCompanion.insert(
            id: id,
            name: trimmed,
            iconName: 'category',
            colorValue: 0xFF6366F1,
            isDefault: const Value(false),
            sortOrder: const Value(100),
          ),
        );
    return true;
  }

  Future<bool> deleteCategory(String id) async {
    final existing = await _db.select(_db.categories).get();
    if (existing.length <= 1) return false;
    await (_db.update(_db.transactions)..where((t) => t.categoryId.equals(id)))
        .write(const TransactionsCompanion(categoryId: Value(null)));
    await (_db.delete(_db.categories)..where((c) => c.id.equals(id))).go();
    return true;
  }

  Future<void> upsertTransaction(TransactionRecord record) async {
    await _db.into(_db.transactions).insertOnConflictUpdate(
          TransactionsCompanion(
            id: Value(record.id),
            amountPaise: Value(record.amountPaise),
            currency: Value(record.currency),
            merchant: Value(record.merchant),
            categoryId: Value(record.categoryId),
            note: Value(record.note),
            direction: Value(record.direction),
            timestamp: Value(record.timestamp),
            sourceApp: Value(record.sourceApp),
            referenceId: Value(record.referenceId),
            detectionSource: Value(record.detectionSource),
            status: Value(record.status),
            categorizationStatus: Value(record.categorizationStatus),
            isShared: Value(record.isShared),
            totalAmountPaise: Value(record.totalAmountPaise),
            personalSharePaise: Value(record.personalSharePaise),
            pendingReimbursementPaise: Value(record.pendingReimbursementPaise),
            createdAt: Value(record.createdAt),
            updatedAt: Value(record.updatedAt),
          ),
        );
  }

  Future<void> deleteTransaction(String id) async {
    await (_db.delete(_db.transactions)..where((t) => t.id.equals(id))).go();
  }

  Future<TransactionRecord?> getByReferenceId(String referenceId) async {
    final query = _db.select(_db.transactions)
      ..where((t) => t.referenceId.equals(referenceId))
      ..limit(1);
    final row = await query.getSingleOrNull();
    return row == null ? null : _mapTransaction(row);
  }

  Future<bool> existsByReferenceId(String referenceId) async {
    final query = _db.select(_db.transactions)
      ..where((t) => t.referenceId.equals(referenceId))
      ..limit(1);
    final result = await query.get();
    return result.isNotEmpty;
  }

  Future<bool> existsRecentSameAmount({
    required int amountPaise,
    required TransactionDirection direction,
    required DateTime timestamp,
  }) async {
    final windowStart = timestamp.subtract(const Duration(minutes: 2));
    final windowEnd = timestamp.add(const Duration(minutes: 2));
    final query = _db.select(_db.transactions)
      ..where((t) =>
          t.totalAmountPaise.equals(amountPaise) &
          t.direction.equalsValue(direction) &
          t.timestamp.isBiggerOrEqualValue(windowStart) &
          t.timestamp.isSmallerOrEqualValue(windowEnd))
      ..limit(1);
    final result = await query.get();
    return result.isNotEmpty;
  }

  Future<void> clearAllData() async {
    await _db.clearAllTransactions();
  }

  Stream<int?> watchMonthlyBudgetPaise() {
    final query = _db.select(_db.appSettings)
      ..where((s) => s.key.equals('monthly_budget_paise'));
    return query.watchSingleOrNull().map(
          (row) => row == null ? null : int.tryParse(row.value),
        );
  }

  Future<void> setMonthlyBudgetPaise(int? paise) async {
    if (paise == null || paise <= 0) {
      await (_db.delete(_db.appSettings)
            ..where((s) => s.key.equals('monthly_budget_paise')))
          .go();
      return;
    }
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion(
            key: const Value('monthly_budget_paise'),
            value: Value(paise.toString()),
          ),
        );
  }

  Stream<bool> watchOnboardingCompleted() {
    final query = _db.select(_db.appSettings)
      ..where((s) => s.key.equals('onboarding_completed'));
    return query.watchSingleOrNull().map((row) => row?.value == 'true');
  }

  Future<void> setOnboardingCompleted(bool completed) async {
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion(
            key: const Value('onboarding_completed'),
            value: Value(completed.toString()),
          ),
        );
  }

  Stream<String?> watchUserName() {
    final query = _db.select(_db.appSettings)
      ..where((s) => s.key.equals('user_name'));
    return query.watchSingleOrNull().map((row) => row?.value);
  }

  Future<void> setUserName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion(
            key: const Value('user_name'),
            value: Value(trimmed),
          ),
        );
  }

  Future<String?> getSetting(String key) async {
    final query = _db.select(_db.appSettings)
      ..where((s) => s.key.equals(key));
    final row = await query.getSingleOrNull();
    return row?.value;
  }

  Future<void> setSetting(String key, String value) async {
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion(
            key: Value(key),
            value: Value(value),
          ),
        );
  }

  TransactionRecord _mapTransaction(Transaction row) {
    return TransactionRecord(
      id: row.id,
      amountPaise: row.amountPaise,
      currency: row.currency,
      merchant: row.merchant,
      categoryId: row.categoryId,
      note: row.note,
      direction: row.direction,
      timestamp: row.timestamp,
      sourceApp: row.sourceApp,
      referenceId: row.referenceId,
      detectionSource: row.detectionSource,
      status: row.status,
      categorizationStatus: row.categorizationStatus,
      isShared: row.isShared,
      totalAmountPaise: row.totalAmountPaise,
      personalSharePaise: row.personalSharePaise,
      pendingReimbursementPaise: row.pendingReimbursementPaise,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  ExpenseCategory _mapCategory(Category row) {
    return ExpenseCategory(
      id: row.id,
      name: row.name,
      iconName: row.iconName,
      colorValue: row.colorValue,
      isDefault: row.isDefault,
      sortOrder: row.sortOrder,
    );
  }
}
