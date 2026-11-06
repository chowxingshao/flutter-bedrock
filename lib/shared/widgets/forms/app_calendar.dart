import 'package:flutter/material.dart';

class AppCalendar extends StatelessWidget {
  const AppCalendar({
    required this.value,
    required this.firstDate,
    required this.lastDate,
    required this.onChanged,
    this.selectableDayPredicate,
    super.key,
  });
  final DateTime value;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTime> onChanged;
  final SelectableDayPredicate? selectableDayPredicate;
  @override
  Widget build(BuildContext context) => CalendarDatePicker(
    // Native initialDate is read only on mount. Keep this controlled value in sync.
    key: ValueKey(DateUtils.dateOnly(value)),
    initialDate: value,
    firstDate: firstDate,
    lastDate: lastDate,
    onDateChanged: onChanged,
    selectableDayPredicate: selectableDayPredicate,
  );
}
