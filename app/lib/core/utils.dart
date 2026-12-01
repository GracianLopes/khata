import 'package:intl/intl.dart';

String initials(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '?';
  final parts = trimmed.split(RegExp(r'\s+'));
  if (parts.length == 1) return parts.first.characters.first.toUpperCase();
  return (parts.first.characters.first + parts.last.characters.first)
      .toUpperCase();
}

extension on String {
  Iterable<String> get characters => split('');
}

String digitsOnly(String value) => value.replaceAll(RegExp(r'[^0-9]'), '');

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

String formatDate(DateTime value) => DateFormat('d MMM yyyy').format(value);

String formatDateTime(DateTime value) =>
    DateFormat('d MMM yyyy, h:mm a').format(value);

int daysUntilDue(DateTime due) {
  final today = dateOnly(DateTime.now());
  return dateOnly(due).difference(today).inDays;
}

String dueLabel(DateTime due) {
  final days = daysUntilDue(due);
  if (days < 0) return '${days.abs()} day${days.abs() == 1 ? '' : 's'} overdue';
  if (days == 0) return 'Due today';
  if (days == 1) return 'Due tomorrow';
  return 'Due in $days days';
}

String directionLabel(String direction) =>
    direction == 'receivable' ? 'You gave' : 'You got';
