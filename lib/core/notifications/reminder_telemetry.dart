import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';

/// Helpers behind the reminder telemetry events (`reminder_scheduled`,
/// `reminder_shown`, `notification_tapped`).
///
/// The mapping and lag functions are pure so they can be unit-tested without a
/// device; [detectOemFamily] is the only part that talks to Android.

const String kUnknownOemFamily = 'unknown';

// Manufacturer string → coarse family. Order matters: the first alias found
// wins, and aliases are matched as substrings so `REDMI Note 12` still lands in
// `xiaomi`. Keep this list short — every extra family is another bucket in
// every reminder report.
const Map<String, List<String>> _oemFamilies = {
  'xiaomi': ['xiaomi', 'redmi', 'poco'],
  'samsung': ['samsung'],
  'oppo': ['oppo', 'realme', 'oneplus'],
  'vivo': ['vivo', 'iqoo'],
  'huawei': ['huawei', 'honor'],
  'transsion': ['tecno', 'infinix', 'itel'],
  'motorola': ['motorola'],
  'google': ['google'],
  'asus': ['asus'],
  'nokia': ['nokia', 'hmd'],
  'sony': ['sony'],
};

/// Collapses a `Build.MANUFACTURER` value into a stable, low-cardinality
/// family name used as the `oem_family` event parameter.
///
/// Raw manufacturer strings are unusable as an analytics parameter: they are
/// high-cardinality, inconsistently cased, and include the same vendor under
/// several names (`Redmi`/`POCO` are Xiaomi, `realme`/`OnePlus` are BBK/OPPO).
String oemFamilyFor(String? manufacturer) {
  final value = (manufacturer ?? '').toLowerCase().trim();
  if (value.isEmpty) return kUnknownOemFamily;
  for (final entry in _oemFamilies.entries) {
    for (final alias in entry.value) {
      if (value.contains(alias)) return entry.key;
    }
  }
  return 'other';
}

String? _cachedOemFamily;

/// Reads the device manufacturer once per process and returns its family.
/// Never throws: a probe failure degrades to [kUnknownOemFamily] so telemetry
/// can't block startup.
Future<String> detectOemFamily() async {
  final cached = _cachedOemFamily;
  if (cached != null) return cached;

  if (!Platform.isAndroid) {
    _cachedOemFamily = kUnknownOemFamily;
    return _cachedOemFamily!;
  }

  try {
    final info = await DeviceInfoPlugin().androidInfo;
    _cachedOemFamily = oemFamilyFor(info.manufacturer);
  } catch (e) {
    debugPrint('ReminderTelemetry: OEM detection failed: $e');
    _cachedOemFamily = kUnknownOemFamily;
  }
  return _cachedOemFamily!;
}

/// Test seam — clears the process-wide cache between cases.
@visibleForTesting
void resetOemFamilyCache() => _cachedOemFamily = null;

/// Seconds between the time the OS was asked to fire a reminder and the moment
/// the app could observe it.
///
/// Clamped at zero (an "early" observation is clock jitter, not a delay) and
/// capped at one day, so a single stale mirror entry cannot poison the metric.
int reminderDelaySeconds(DateTime scheduledAt, DateTime observedAt) {
  final seconds = observedAt.difference(scheduledAt).inSeconds;
  if (seconds < 0) return 0;
  const oneDay = 24 * 60 * 60;
  return seconds > oneDay ? oneDay : seconds;
}
