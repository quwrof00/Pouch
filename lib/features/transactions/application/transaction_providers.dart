import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expensesapp/app/theme/app_colors.dart';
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

final monthlyBudgetStreamProvider = StreamProvider<int?>((ref) {
  return ref.watch(transactionRepositoryProvider).watchMonthlyBudgetPaise();
});

final onboardingCompletedStreamProvider = StreamProvider<bool>((ref) {
  return ref.watch(transactionRepositoryProvider).watchOnboardingCompleted();
});

final userNameStreamProvider = StreamProvider<String?>((ref) {
  return ref.watch(transactionRepositoryProvider).watchUserName();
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

  var eventQueue = Future<void>.value();

  final sub = _transactionEventChannel.receiveBroadcastStream().listen((event) {
    eventQueue = eventQueue.then((_) async {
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
      final categoryId = event['categoryId'] as String?;
      final note = event['note'] as String?;
      final refId = event['referenceId'] as String?;
      final isShared = (event['isShared'] as bool?) ?? false;
      final totalAmountPaise =
          (event['totalAmountPaise'] as num?)?.toInt() ?? amountPaise;
      final personalSharePaise =
          (event['personalSharePaise'] as num?)?.toInt() ?? amountPaise;
      final pendingReimbursementPaise =
          (event['pendingReimbursementPaise'] as num?)?.toInt() ?? 0;

      if (categoryId != null && refId != null) {
        final repo = ref.read(transactionRepositoryProvider);
        final existing = await repo.getByReferenceId(refId);
        if (existing != null) {
          await repo.upsertTransaction(
            existing.copyWith(
              merchant: merchant,
              categoryId: categoryId,
              note: note ?? existing.note,
              isShared: isShared,
              amountPaise: personalSharePaise,
              totalAmountPaise: totalAmountPaise,
              personalSharePaise: personalSharePaise,
              pendingReimbursementPaise: pendingReimbursementPaise,
              status: TransactionStatus.categorized,
              categorizationStatus: CategorizationStatus.categorized,
              updatedAt: DateTime.now(),
            ),
          );
          return;
        }
        final now = DateTime.now();
        await repo.upsertTransaction(
          TransactionRecord(
            id: '${refId}_${now.millisecondsSinceEpoch}',
            amountPaise: personalSharePaise,
            currency: (event['currency'] as String?) ?? 'INR',
            merchant: merchant,
            categoryId: categoryId,
            note: note,
            direction: directionStr == 'credit'
                ? TransactionDirection.credit
                : TransactionDirection.debit,
            timestamp: DateTime.fromMillisecondsSinceEpoch(timestampMillis),
            sourceApp: (event['sourceApp'] as String?) ?? 'Bank SMS',
            referenceId: refId,
            detectionSource: DetectionSource.notification,
            status: TransactionStatus.categorized,
            categorizationStatus: CategorizationStatus.categorized,
            isShared: isShared,
            totalAmountPaise: totalAmountPaise,
            personalSharePaise: personalSharePaise,
            pendingReimbursementPaise: pendingReimbursementPaise,
            createdAt: now,
            updatedAt: now,
          ),
        );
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
        referenceId: refId,
        detectionSource: DetectionSource.notification,
      );
      await ingestion.ingest(payload);
    }).catchError((_) {});
  });
  ref.onDispose(sub.cancel);
});

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    unawaited(_load());
    return ThemeMode.dark;
  }

  Future<void> _load() async {
    final saved =
        await ref.read(transactionRepositoryProvider).getSetting('theme_mode');
    if (saved == null) return;
    final parsed = ThemeMode.values.where((m) => m.name == saved).firstOrNull;
    if (parsed != null) state = parsed;
  }

  void setThemeMode(ThemeMode mode) {
    state = mode;
    unawaited(
      ref
          .read(transactionRepositoryProvider)
          .setSetting('theme_mode', mode.name),
    );
  }
}

final themePresetProvider =
    NotifierProvider<ThemePresetNotifier, AppThemePreset>(
  ThemePresetNotifier.new,
);

class ThemePresetNotifier extends Notifier<AppThemePreset> {
  @override
  AppThemePreset build() {
    unawaited(_load());
    return AppThemePreset.obsidianIndigo;
  }

  Future<void> _load() async {
    final saved = await ref
        .read(transactionRepositoryProvider)
        .getSetting('theme_preset');
    if (saved == null) return;
    final parsed =
        AppThemePreset.values.where((p) => p.name == saved).firstOrNull;
    if (parsed != null) state = parsed;
  }

  void setPreset(AppThemePreset preset) {
    state = preset;
    unawaited(
      ref
          .read(transactionRepositoryProvider)
          .setSetting('theme_preset', preset.name),
    );
  }
}

class DailyReminderState {
  final bool enabled;
  final TimeOfDay time;

  const DailyReminderState({required this.enabled, required this.time});
}

final dailyReminderProvider =
    NotifierProvider<DailyReminderNotifier, DailyReminderState>(
  DailyReminderNotifier.new,
);

class DailyReminderNotifier extends Notifier<DailyReminderState> {
  @override
  DailyReminderState build() {
    unawaited(_load());
    return const DailyReminderState(
      enabled: true,
      time: TimeOfDay(hour: 22, minute: 0),
    );
  }

  Future<void> _load() async {
    final repo = ref.read(transactionRepositoryProvider);
    final enabledStr = await repo.getSetting('daily_reminder_enabled');
    final timeStr = await repo.getSetting('daily_reminder_time');
    final enabled = enabledStr == null ? true : enabledStr == 'true';
    var time = const TimeOfDay(hour: 22, minute: 0);
    if (timeStr != null && timeStr.contains(':')) {
      final parts = timeStr.split(':');
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null) {
        time = TimeOfDay(hour: h, minute: m);
      }
    }
    state = DailyReminderState(enabled: enabled, time: time);
    await _syncPlatform(state);
  }

  Future<void> update({bool? enabled, TimeOfDay? time}) async {
    final next = DailyReminderState(
      enabled: enabled ?? state.enabled,
      time: time ?? state.time,
    );
    state = next;
    final repo = ref.read(transactionRepositoryProvider);
    await repo.setSetting('daily_reminder_enabled', next.enabled.toString());
    await repo.setSetting(
      'daily_reminder_time',
      '${next.time.hour}:${next.time.minute}',
    );
    await _syncPlatform(next);
  }

  Future<void> _syncPlatform(DailyReminderState s) async {
    if (!Platform.isAndroid) return;
    try {
      if (s.enabled) {
        await _notificationAccessChannel.invokeMethod('scheduleDailyReminder', {
          'hour': s.time.hour,
          'minute': s.time.minute,
        });
      } else {
        await _notificationAccessChannel.invokeMethod('cancelDailyReminder');
      }
    } catch (_) {}
  }
}
