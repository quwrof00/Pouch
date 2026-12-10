enum TransactionDirection {
  debit,
  credit;

  String get label => this == debit ? 'Expense' : 'Income';
}

enum DetectionSource {
  manual,
  notification,
  statementImport;

  String get label {
    switch (this) {
      case DetectionSource.manual:
        return 'Manual';
      case DetectionSource.notification:
        return 'Notification';
      case DetectionSource.statementImport:
        return 'Import';
    }
  }
}

enum TransactionStatus {
  pendingCategorization,
  categorized,
  pendingVerification,
  ignored;

  String get label {
    switch (this) {
      case TransactionStatus.pendingCategorization:
        return 'Needs categorization';
      case TransactionStatus.categorized:
        return 'Categorized';
      case TransactionStatus.pendingVerification:
        return 'Pending verification';
      case TransactionStatus.ignored:
        return 'Ignored';
    }
  }
}

enum CategorizationStatus {
  uncategorized,
  categorized,
  autoCategorized,
}
