import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Which alarm mode the OS was actually given for a reminder.
///
/// Android 14+ denies `SCHEDULE_EXACT_ALARM` by default, so the app schedules
/// inexact alarms when the permission is missing. That decision used to be an
/// inline ternary inside `NotificationService`; it lives here so the fallback
/// can be asserted without a platform channel.
AndroidScheduleMode chooseScheduleMode({required bool canScheduleExact}) {
  return canScheduleExact
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;
}

/// Whether a computed slot is still safe to hand to the OS.
///
/// Inexact alarms can be registered slightly late and delivered later still, so
/// the scheduler already drops slots within two minutes of "now" and an alarm is
/// never queued for a moment that has effectively passed. Keeping that rule in
/// one named predicate lets the inexact path be tested without a channel.
bool isSlotStillSchedulable(
  DateTime scheduledAt,
  DateTime now, {
  Duration buffer = const Duration(minutes: 2),
}) {
  return scheduledAt.isAfter(now.add(buffer));
}
