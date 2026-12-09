import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

String alarmTime(BuildContext context, int hour, int minute) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: hour, minute: minute),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

String shortDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}';
}

String friendlyError(Object e) {
  if (e is StateError) return e.message.toString();
  if (e is PlatformException) {
    return e.message ?? 'Android could not complete this action.';
  }
  return 'Something went wrong. Please try again.';
}

void showError(BuildContext context, Object error) =>
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(friendlyError(error)),
        behavior: SnackBarBehavior.floating,
      ),
    );
