import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  static final DateFormat _monthYear = DateFormat('MMMM yyyy');
  static final DateFormat _dayHeader = DateFormat('EEE, d MMM');
  static final DateFormat _time = DateFormat('h:mm a');
  static final DateFormat _shortDate = DateFormat('d MMM, h:mm a');

  static String monthYear(DateTime date) => _monthYear.format(date);

  static String dayHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    if (target == today) return 'Today';
    if (target == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return _dayHeader.format(date);
  }

  static String time(DateTime date) => _time.format(date);

  static String shortDateTime(DateTime date) => _shortDate.format(date);
}
