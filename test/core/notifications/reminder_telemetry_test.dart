import 'package:flutter_test/flutter_test.dart';
import 'package:random_recall/core/notifications/reminder_telemetry.dart';

// Pure logic tests — no plugins, no device, no Flutter context.

void main() {
  group('oemFamilyFor', () {
    test('maps the common vendors', () {
      expect(oemFamilyFor('Xiaomi'), 'xiaomi');
      expect(oemFamilyFor('samsung'), 'samsung');
      expect(oemFamilyFor('OPPO'), 'oppo');
      expect(oemFamilyFor('vivo'), 'vivo');
      expect(oemFamilyFor('HUAWEI'), 'huawei');
      expect(oemFamilyFor('Google'), 'google');
    });

    test('maps sub-brands onto their parent family', () {
      expect(oemFamilyFor('Redmi'), 'xiaomi');
      expect(oemFamilyFor('POCO'), 'xiaomi');
      expect(oemFamilyFor('realme'), 'oppo');
      expect(oemFamilyFor('OnePlus'), 'oppo');
      expect(oemFamilyFor('iQOO'), 'vivo');
      expect(oemFamilyFor('HONOR'), 'huawei');
      expect(oemFamilyFor('Infinix'), 'transsion');
      expect(oemFamilyFor('TECNO'), 'transsion');
    });

    test('is case- and whitespace-insensitive', () {
      expect(oemFamilyFor('  XiAoMi  '), 'xiaomi');
    });

    test('unknown vendors land in "other", missing data in "unknown"', () {
      expect(oemFamilyFor('Fairphone'), 'other');
      expect(oemFamilyFor(null), kUnknownOemFamily);
      expect(oemFamilyFor(''), kUnknownOemFamily);
      expect(oemFamilyFor('   '), kUnknownOemFamily);
    });
  });

  group('reminderDelaySeconds', () {
    final scheduled = DateTime(2026, 12, 2, 9, 0, 0);

    test('on-time delivery is 0', () {
      expect(reminderDelaySeconds(scheduled, scheduled), 0);
    });

    test('late delivery reports the elapsed seconds', () {
      expect(
        reminderDelaySeconds(
          scheduled,
          scheduled.add(const Duration(minutes: 7)),
        ),
        420,
      );
    });

    test('an early observation is clamped to 0, never negative', () {
      expect(
        reminderDelaySeconds(
          scheduled,
          scheduled.subtract(const Duration(minutes: 3)),
        ),
        0,
      );
    });

    test('a stale entry is capped at one day', () {
      expect(
        reminderDelaySeconds(scheduled, scheduled.add(const Duration(days: 3))),
        24 * 60 * 60,
      );
    });
  });
}
