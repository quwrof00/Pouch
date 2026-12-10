import 'package:expensesapp/features/transactions/domain/transaction_enums.dart';
import 'package:expensesapp/features/transactions/domain/transaction_model.dart';

/// Normalized transaction payload produced by a platform notification parser.
class NormalizedTransaction {
  final int amountPaise;
  final String currency;
  final String merchant;
  final TransactionDirection direction;
  final DateTime timestamp;
  final String sourceApp;
  final String? referenceId;
  final DetectionSource detectionSource;

  const NormalizedTransaction({
    required this.amountPaise,
    this.currency = 'INR',
    required this.merchant,
    required this.direction,
    required this.timestamp,
    required this.sourceApp,
    this.referenceId,
    this.detectionSource = DetectionSource.notification,
  });
}

enum NotificationAccessStatus {
  notConfigured,
  denied,
  granted,
  unavailable,
}

/// Interface for future Android NotificationListenerService ingestion pipeline.
abstract class TransactionIngestionService {
  Future<TransactionRecord?> ingest(NormalizedTransaction payload);
}

/// Interface for checking whether an incoming transaction is a duplicate.
abstract class DeduplicationService {
  Future<bool> isDuplicate(NormalizedTransaction payload);
}

/// Interface for checking and requesting Android notification listener access.
abstract class NotificationAccessService {
  Future<NotificationAccessStatus> getStatus();
  Future<void> openSystemSettings();
}

/// Stub implementation used until native Android NotificationListenerService is wired.
class StubNotificationAccessService implements NotificationAccessService {
  @override
  Future<NotificationAccessStatus> getStatus() async {
    return NotificationAccessStatus.notConfigured;
  }

  @override
  Future<void> openSystemSettings() async {
    // Native Android intent will be implemented in Phase 2.
  }
}
