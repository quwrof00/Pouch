import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expensesapp/core/database/app_database.dart';
import 'package:expensesapp/features/transactions/data/android_notification_access_service.dart';
import 'package:expensesapp/features/transactions/data/transaction_ingestion_service.dart';
import 'package:expensesapp/features/transactions/data/transaction_repository.dart';
import 'package:expensesapp/features/transactions/domain/category_model.dart';
import 'package:expensesapp/features/transactions/domain/notification_detection_interfaces.dart';
import 'package:expensesapp/features/transactions/domain/transaction_enums.dart';
import 'package:expensesapp/features/transactions/domain/transaction_model.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(appDatabaseProvider));
});

final transactionsStreamProvider =
    StreamProvider<List<TransactionRecord>>((ref) {
  return ref.watch(transactionRepositoryProvider).watchAllTransactions();
});

final categoriesStreamProvider = StreamProvider<List<ExpenseCategory>>((ref) {
  return ref.watch(transactionRepositoryProvider).watchCategories();
});

final notificationAccessServiceProvider =
    Provider<NotificationAccessService>((ref) {
  if (Platform.isAndroid) {
    return AndroidNotificationAccessService();
  }
  return StubNotificationAccessService();
});

final notificationAccessStatusProvider =
    FutureProvider<NotificationAccessStatus>((ref) {
  return ref.watch(notificationAccessServiceProvider).getStatus();
});

final transactionIngestionServiceProvider =
    Provider<TransactionIngestionService>((ref) {
  final repo = ref.watch(transactionRepositoryProvider);
  return DefaultTransactionIngestionService(
    repo,
    DefaultDeduplicationService(repo),
  );
});

const _transactionEventChannel =
    EventChannel('com.example.expensesapp/transaction_events');
const _notificationAccessChannel =
    MethodChannel('com.example.expensesapp/notification_access');

final pendingOpenReferenceIdProvider =
    NotifierProvider<PendingOpenReferenceIdNotifier, String?>(
  PendingOpenReferenceIdNotifier.new,
);

class PendingOpenReferenceIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setReferenceId(String? id) => state = id;
}

final notificationEventListenerProvider = Provider<void>((ref) {
  if (!Platform.isAndroid) return;
  final ingestion = ref.watch(transactionIngestionServiceProvider);

  // Check if app was cold-started from a notification tap
  unawaited(
    _notificationAccessChannel
        .invokeMethod<String>('getInitialNotificationReferenceId')
        .then((refId) {
      if (refId != null && refId.isNotEmpty) {
        ref.read(pendingOpenReferenceIdProvider.notifier).setReferenceId(refId);
      }
    }).catchError((_) {}),
  );

  final sub = _transactionEventChannel.receiveBroadcastStream().listen((event) {
    if (event is! Map) return;
    final openRefId = event['openReferenceId'] as String?;
    if (openRefId != null && openRefId.isNotEmpty) {
      ref
          .read(pendingOpenReferenceIdProvider.notifier)
          .setReferenceId(openRefId);
      return;
    }

    final amountPaise = (event['amountPaise'] as num?)?.toInt();
    final merchant = event['merchant'] as String?;
    final directionStr = event['direction'] as String?;
    final timestampMillis = (event['timestampMillis'] as num?)?.toInt();
    if (amountPaise == null || merchant == null || timestampMillis == null) {
      return;
    }
    final payload = NormalizedTransaction(
      amountPaise: amountPaise,
      currency: (event['currency'] as String?) ?? 'INR',
      merchant: merchant,
      direction: directionStr == 'credit'
          ? TransactionDirection.credit
          : TransactionDirection.debit,
      timestamp: DateTime.fromMillisecondsSinceEpoch(timestampMillis),
      sourceApp: (event['sourceApp'] as String?) ?? 'Google Pay',
      referenceId: event['referenceId'] as String?,
      detectionSource: DetectionSource.notification,
    );
    unawaited(ingestion.ingest(payload));
  });
  ref.onDispose(sub.cancel);
});

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.dark;

  void setThemeMode(ThemeMode mode) => state = mode;
}
