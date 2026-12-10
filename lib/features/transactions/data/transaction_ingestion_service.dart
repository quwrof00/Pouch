import 'package:uuid/uuid.dart';
import 'package:expensesapp/features/transactions/data/transaction_repository.dart';
import 'package:expensesapp/features/transactions/domain/notification_detection_interfaces.dart';
import 'package:expensesapp/features/transactions/domain/transaction_enums.dart';
import 'package:expensesapp/features/transactions/domain/transaction_model.dart';

class DefaultDeduplicationService implements DeduplicationService {
  final TransactionRepository _repository;

  DefaultDeduplicationService(this._repository);

  @override
  Future<bool> isDuplicate(NormalizedTransaction payload) async {
    if (payload.referenceId != null && payload.referenceId!.isNotEmpty) {
      return _repository.existsByReferenceId(payload.referenceId!);
    }
    return false;
  }
}

class DefaultTransactionIngestionService implements TransactionIngestionService {
  final TransactionRepository _repository;
  final DeduplicationService _deduplicationService;

  DefaultTransactionIngestionService(
    this._repository,
    this._deduplicationService,
  );

  @override
  Future<TransactionRecord?> ingest(NormalizedTransaction payload) async {
    if (await _deduplicationService.isDuplicate(payload)) {
      return null;
    }

    final now = DateTime.now();
    final record = TransactionRecord(
      id: const Uuid().v4(),
      amountPaise: payload.amountPaise,
      currency: payload.currency,
      merchant: payload.merchant,
      categoryId: null,
      direction: payload.direction,
      timestamp: payload.timestamp,
      sourceApp: payload.sourceApp,
      referenceId: payload.referenceId,
      detectionSource: payload.detectionSource,
      status: TransactionStatus.pendingCategorization,
      categorizationStatus: CategorizationStatus.uncategorized,
      isShared: false,
      totalAmountPaise: payload.amountPaise,
      personalSharePaise: payload.amountPaise,
      pendingReimbursementPaise: 0,
      createdAt: now,
      updatedAt: now,
    );

    await _repository.upsertTransaction(record);
    return record;
  }
}
