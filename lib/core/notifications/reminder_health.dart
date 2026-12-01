import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../utils/battery_optimization.dart';
import 'notification_service.dart';

/// The Android skin whose background policy is likely to eat reminders.
///
/// Only the three families the app has actually seen silently drop alarms are
/// modelled; everything else is [stock] and gets the generic advice.
enum OemFamily { hyperos, colorOs, funtouch, stock }

/// Maps a build's manufacturer/brand onto the OEM family.
///
/// Pure and lenient on purpose: brands appear in `manufacturer`, in `brand`,
/// or in both depending on the device (Redmi phones report brand `Redmi`,
/// POCO phones `POCO`, realme `realme`), so both fields are matched.
OemFamily oemFamilyFor({required String manufacturer, required String brand}) {
  final fields = [manufacturer.toLowerCase(), brand.toLowerCase()];

  bool has(Set<String> names) =>
      fields.any((f) => f.isNotEmpty && names.any(f.contains));

  if (has({'xiaomi', 'poco', 'redmi'})) return OemFamily.hyperos;
  if (has({'oppo', 'realme', 'oneplus'})) return OemFamily.colorOs;
  if (has({'vivo', 'iqoo'})) return OemFamily.funtouch;
  return OemFamily.stock;
}

/// One thing that silently stops reminders.
enum ReminderIssue { notifications, exactAlarms, battery }

/// A snapshot of the three OS capabilities a reminder needs.
class ReminderHealth {
  const ReminderHealth({
    required this.notificationsEnabled,
    required this.exactAlarmsAllowed,
    required this.batteryUnrestricted,
  });

  /// Used before the first check finishes, and on non-Android platforms where
  /// none of these restrictions exist: nothing is reported as broken until a
  /// check proves otherwise, so the screen never opens on a false alarm.
  const ReminderHealth.optimistic()
    : notificationsEnabled = true,
      exactAlarmsAllowed = true,
      batteryUnrestricted = true;

  /// POST_NOTIFICATIONS granted and the channel enabled.
  final bool notificationsEnabled;

  /// SCHEDULE_EXACT_ALARM granted (denied by default on Android 14+).
  final bool exactAlarmsAllowed;

  /// App is exempt from Doze / vendor battery management.
  final bool batteryUnrestricted;

  bool get isHealthy => issues.isEmpty;

  List<ReminderIssue> get issues => [
    if (!notificationsEnabled) ReminderIssue.notifications,
    if (!exactAlarmsAllowed) ReminderIssue.exactAlarms,
    if (!batteryUnrestricted) ReminderIssue.battery,
  ];
}

/// Reads the live state from the OS. Every probe fails "open" (healthy) so a
/// platform-channel hiccup shows "all good" instead of a scary false warning.
class ReminderHealthService {
  ReminderHealthService._();

  static Future<OemFamily> oemFamily() async {
    if (!Platform.isAndroid) return OemFamily.stock;
    try {
      final info = await DeviceInfoPlugin().androidInfo;
      return oemFamilyFor(manufacturer: info.manufacturer, brand: info.brand);
    } catch (_) {
      return OemFamily.stock;
    }
  }

  static Future<ReminderHealth> check() async {
    if (!Platform.isAndroid) return const ReminderHealth.optimistic();

    final notifications = await _notificationsEnabled();
    final exact = await canScheduleExactAlarms();
    final battery = await isIgnoringBatteryOptimizations();

    return ReminderHealth(
      notificationsEnabled: notifications,
      exactAlarmsAllowed: exact,
      batteryUnrestricted: battery,
    );
  }

  static Future<bool> _notificationsEnabled() async {
    try {
      return await NotificationService.instance.hasPermission();
    } catch (_) {
      return true;
    }
  }

  /// Whether the OS will honour an exact alarm. True when unknown: the
  /// schedule path already falls back to inexact delivery on failure.
  static Future<bool> canScheduleExactAlarms() async {
    try {
      final android = FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.canScheduleExactNotifications() ?? true;
    } catch (_) {
      return true;
    }
  }
}
