import 'package:expensesapp/features/transactions/domain/transaction_enums.dart';

class TransactionRecord {
  final String id;
  final int amountPaise;
  final String currency;
  final String merchant;
  final String? categoryId;
  final String? note;
  final TransactionDirection direction;
  final DateTime timestamp;
  final String? sourceApp;
  final String? referenceId;
  final DetectionSource detectionSource;
  final TransactionStatus status;
  final CategorizationStatus categorizationStatus;
  final bool isShared;
  final int totalAmountPaise;
  final int personalSharePaise;
  final int pendingReimbursementPaise;
  final DateTime createdAt;
  final DateTime updatedAt;

  const TransactionRecord({
    required this.id,
    required this.amountPaise,
    this.currency = 'INR',
    required this.merchant,
    this.categoryId,
    this.note,
    required this.direction,
    required this.timestamp,
    this.sourceApp,
    this.referenceId,
    this.detectionSource = DetectionSource.manual,
    this.status = TransactionStatus.categorized,
    this.categorizationStatus = CategorizationStatus.categorized,
    this.isShared = false,
    required this.totalAmountPaise,
    required this.personalSharePaise,
    this.pendingReimbursementPaise = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Effective personal spending in paise for this transaction.
  /// For shared expenses, this is [personalSharePaise]; otherwise [amountPaise].
  int get effectivePersonalPaise =>
      isShared ? personalSharePaise : amountPaise;

  bool get needsCategorization =>
      status == TransactionStatus.pendingCategorization ||
      categorizationStatus == CategorizationStatus.uncategorized ||
      categoryId == null;

  TransactionRecord copyWith({
    String? id,
    int? amountPaise,
    String? currency,
    String? merchant,
    String? categoryId,
    bool clearCategory = false,
    String? note,
    TransactionDirection? direction,
    DateTime? timestamp,
    String? sourceApp,
    String? referenceId,
    DetectionSource? detectionSource,
    TransactionStatus? status,
    CategorizationStatus? categorizationStatus,
    bool? isShared,
    int? totalAmountPaise,
    int? personalSharePaise,
    int? pendingReimbursementPaise,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TransactionRecord(
      id: id ?? this.id,
      amountPaise: amountPaise ?? this.amountPaise,
      currency: currency ?? this.currency,
      merchant: merchant ?? this.merchant,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      note: note ?? this.note,
      direction: direction ?? this.direction,
      timestamp: timestamp ?? this.timestamp,
      sourceApp: sourceApp ?? this.sourceApp,
      referenceId: referenceId ?? this.referenceId,
      detectionSource: detectionSource ?? this.detectionSource,
      status: status ?? this.status,
      categorizationStatus: categorizationStatus ?? this.categorizationStatus,
      isShared: isShared ?? this.isShared,
      totalAmountPaise: totalAmountPaise ?? this.totalAmountPaise,
      personalSharePaise: personalSharePaise ?? this.personalSharePaise,
      pendingReimbursementPaise:
          pendingReimbursementPaise ?? this.pendingReimbursementPaise,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
