import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:expensesapp/features/transactions/domain/transaction_enums.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

@TableIndex(name: 'idx_transactions_timestamp', columns: {#timestamp})
@TableIndex(name: 'idx_transactions_category', columns: {#categoryId})
@TableIndex(name: 'idx_transactions_status', columns: {#status})
@TableIndex(name: 'idx_transactions_ref', columns: {#referenceId})
class Transactions extends Table {
  TextColumn get id => text()();
  IntColumn get amountPaise => integer()();
  TextColumn get currency => text().withDefault(const Constant('INR'))();
  TextColumn get merchant => text()();
  TextColumn get categoryId => text().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get direction => textEnum<TransactionDirection>()();
  DateTimeColumn get timestamp => dateTime()();
  TextColumn get sourceApp => text().nullable()();
  TextColumn get referenceId => text().nullable()();
  TextColumn get detectionSource => textEnum<DetectionSource>()();
  TextColumn get status => textEnum<TransactionStatus>()();
  TextColumn get categorizationStatus => textEnum<CategorizationStatus>()();
  BoolColumn get isShared => boolean().withDefault(const Constant(false))();
  IntColumn get totalAmountPaise => integer()();
  IntColumn get personalSharePaise => integer()();
  IntColumn get pendingReimbursementPaise =>
      integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get iconName => text()();
  IntColumn get colorValue => integer()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(true))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [Transactions, Categories, AppSettings])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await _seedDefaultCategories();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.createTable(appSettings);
          }
        },
        beforeOpen: (details) async {
          await customStatement(
            'CREATE TABLE IF NOT EXISTS app_settings (key TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL)',
          );
        },
      );

  Future<void> _seedDefaultCategories() async {
    const defaults = [
      ('food', 'Food', 'restaurant', 0xFF5B8DEF, 1),
      ('transport', 'Transport', 'directions_car', 0xFF34D399, 2),
      ('shopping', 'Shopping', 'shopping_bag', 0xFFA78BFA, 3),
      ('entertainment', 'Entertainment', 'movie', 0xFFF472B6, 4),
      ('bills', 'Bills', 'receipt_long', 0xFFFBBF24, 5),
      ('education', 'Education', 'school', 0xFF38BDF8, 6),
      ('health', 'Health', 'favorite', 0xFFF87171, 7),
      ('subscriptions', 'Subscriptions', 'autorenew', 0xFFFB923C, 8),
      ('other', 'Other', 'category', 0xFF94A3B8, 9),
    ];

    await batch((batch) {
      batch.insertAll(
        categories,
        [
          for (final item in defaults)
            CategoriesCompanion.insert(
              id: item.$1,
              name: item.$2,
              iconName: item.$3,
              colorValue: item.$4,
              isDefault: const Value(true),
              sortOrder: Value(item.$5),
            ),
        ],
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  /// Deletes all transactions while preserving default categories.
  Future<void> clearAllTransactions() async {
    await delete(transactions).go();
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'expenses_app.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
