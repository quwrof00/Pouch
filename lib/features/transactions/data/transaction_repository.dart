import 'package:drift/drift.dart';
import 'package:expensesapp/core/database/app_database.dart';
import 'package:expensesapp/features/transactions/domain/category_model.dart';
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

  Future<bool> existsByReferenceId(String referenceId) async {
    final query = _db.select(_db.transactions)
      ..where((t) => t.referenceId.equals(referenceId))
      ..limit(1);
    final result = await query.get();
    return result.isNotEmpty;
  }

  Future<void> clearAllData() async {
    await _db.clearAllTransactions();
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
