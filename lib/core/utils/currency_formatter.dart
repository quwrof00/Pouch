import 'package:intl/intl.dart';

class CurrencyFormatter {
  CurrencyFormatter._();

  static final NumberFormat _inrFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final NumberFormat _inrCompactFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  /// Formats [paise] (integer) into ₹1,234.56 or ₹1,234 if whole rupees when [compactIfWhole] is true.
  static String formatPaise(int paise, {bool compactIfWhole = true}) {
    final rupees = paise / 100.0;
    if (compactIfWhole && paise % 100 == 0) {
      return _inrCompactFormat.format(rupees);
    }
    return _inrFormat.format(rupees);
  }

  /// Parses a user-entered rupee string (e.g. "300.50") into integer paise.
  static int? parseRupeesToPaise(String input) {
    final cleaned = input.replaceAll(RegExp(r'[^0-9.]'), '');
    if (cleaned.isEmpty) return null;
    final value = double.tryParse(cleaned);
    if (value == null || value.isNaN || value.isInfinite) return null;
    return (value * 100).round();
  }
}
