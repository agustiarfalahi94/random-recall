import 'package:flutter_test/flutter_test.dart';
import 'package:random_recall/core/notifications/reminder_health.dart';

void main() {
  group('oemFamilyFor', () {
    test('maps Xiaomi, Redmi and POCO builds to HyperOS', () {
      expect(
        oemFamilyFor(manufacturer: 'Xiaomi', brand: 'Redmi'),
        OemFamily.hyperos,
      );
      expect(
        oemFamilyFor(manufacturer: 'Xiaomi', brand: 'POCO'),
        OemFamily.hyperos,
      );
      expect(
        oemFamilyFor(manufacturer: 'Xiaomi', brand: 'Xiaomi'),
        OemFamily.hyperos,
      );
    });

    test('maps OPPO, realme and OnePlus builds to ColorOS', () {
      expect(
        oemFamilyFor(manufacturer: 'OPPO', brand: 'OPPO'),
        OemFamily.colorOs,
      );
      expect(
        oemFamilyFor(manufacturer: 'realme', brand: 'realme'),
        OemFamily.colorOs,
      );
      expect(
        oemFamilyFor(manufacturer: 'OnePlus', brand: 'OnePlus'),
        OemFamily.colorOs,
      );
    });

    test('maps vivo and iQOO builds to Funtouch', () {
      expect(
        oemFamilyFor(manufacturer: 'vivo', brand: 'vivo'),
        OemFamily.funtouch,
      );
      expect(
        oemFamilyFor(manufacturer: 'vivo', brand: 'iQOO'),
        OemFamily.funtouch,
      );
    });

    test('falls back to stock for other and empty builds', () {
      expect(
        oemFamilyFor(manufacturer: 'Google', brand: 'google'),
        OemFamily.stock,
      );
      expect(
        oemFamilyFor(manufacturer: 'samsung', brand: 'samsung'),
        OemFamily.stock,
      );
      expect(oemFamilyFor(manufacturer: '', brand: ''), OemFamily.stock);
    });

    test('is case-insensitive', () {
      expect(
        oemFamilyFor(manufacturer: 'XIAOMI', brand: 'redmi'),
        OemFamily.hyperos,
      );
    });
  });

  group('ReminderHealth', () {
    test('reports no issues when everything is allowed', () {
      const health = ReminderHealth(
        notificationsEnabled: true,
        exactAlarmsAllowed: true,
        batteryUnrestricted: true,
      );
      expect(health.isHealthy, isTrue);
      expect(health.issues, isEmpty);
    });

    test('lists every blocked capability, notifications first', () {
      const health = ReminderHealth(
        notificationsEnabled: false,
        exactAlarmsAllowed: false,
        batteryUnrestricted: false,
      );
      expect(health.isHealthy, isFalse);
      expect(health.issues, [
        ReminderIssue.notifications,
        ReminderIssue.exactAlarms,
        ReminderIssue.battery,
      ]);
    });

    test('flags only the missing capability', () {
      const health = ReminderHealth(
        notificationsEnabled: true,
        exactAlarmsAllowed: false,
        batteryUnrestricted: true,
      );
      expect(health.issues, [ReminderIssue.exactAlarms]);
    });

    test('optimistic snapshot reports nothing broken', () {
      const health = ReminderHealth.optimistic();
      expect(health.isHealthy, isTrue);
    });
  });
}
