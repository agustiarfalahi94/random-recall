import 'dart:math';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:random_recall/core/notifications/notification_scheduler.dart';
import 'package:random_recall/core/notifications/schedule_mode.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

// Determinism tests for NotificationScheduler.computeSlots — the cases that are
// invisible in code review and only show up on a user's phone: the two DST days
// of the year, a phone that changed timezone, the exact edges of the active
// window, and Android granting only inexact alarms.
//
// Pure logic only: no plugins, no DB, no Flutter context.

void main() {
  setUpAll(tz_data.initializeTimeZones);

  void useZone(String name) => tz.setLocalLocation(tz.getLocation(name));

  /// "HH:mm" per slot, so a failure prints the schedule instead of an instant.
  List<String> clock(List<ScheduledSlot> slots) => [
    for (final slot in slots)
      '${slot.scheduledAt.hour.toString().padLeft(2, '0')}:'
          '${slot.scheduledAt.minute.toString().padLeft(2, '0')}',
  ];

  List<ScheduledSlot> slotsFor({
    required tz.TZDateTime now,
    int startHour = 9,
    int endHour = 17,
    int frequency = 3,
    Set<int> activeDays = const {1, 2, 3, 4, 5, 6, 7},
    List<int> questionIds = const [1, 2, 3, 4, 5, 6, 7, 8],
    int seed = 0,
  }) {
    return NotificationScheduler.computeSlots(
      randomAnytime: false,
      startHour: startHour,
      endHour: endHour,
      frequency: frequency,
      activeDays: activeDays,
      now: now,
      questionIds: questionIds,
      random: Random(seed),
    );
  }

  List<ScheduledSlot> onDay(List<ScheduledSlot> slots, int month, int day) => [
    for (final slot in slots)
      if (slot.scheduledAt.month == month && slot.scheduledAt.day == day) slot,
  ];

  // ── DST, spring forward ─────────────────────────────────────────────────────
  // America/New_York jumps 02:00 EST → 03:00 EDT on Sunday 8 March 2026. A 1→4
  // window is only two real hours long that day.

  group('spring-forward day (New York, 2026-03-08)', () {
    setUp(() => useZone('America/New_York'));

    test('a 1→4 window never emits a slot outside 01:00–03:59', () {
      // Saturday noon, so Sunday 8 March is the first scheduled day.
      final now = tz.TZDateTime(tz.local, 2026, 3, 7, 12);
      final slots = slotsFor(
        now: now,
        startHour: 1,
        endHour: 4,
        frequency: 4,
        activeDays: {7}, // Sundays only
      );
      final sunday = onDay(slots, 3, 8);
      expect(sunday, hasLength(4), reason: 'schedule was ${clock(sunday)}');
      for (final slot in sunday) {
        expect(
          slot.scheduledAt.hour,
          inInclusiveRange(1, 3),
          reason:
              'slot ${slot.scheduledAt} fell outside the 01:00–04:00 window '
              '(whole day: ${clock(sunday)})',
        );
      }
    });

    test('slots stay strictly inside the window on every following day', () {
      for (var seed = 0; seed < 8; seed++) {
        final now = tz.TZDateTime(tz.local, 2026, 3, 7, 12);
        final slots = slotsFor(
          now: now,
          startHour: 1,
          endHour: 4,
          frequency: 3,
          activeDays: {7},
          seed: seed,
        );
        for (final slot in slots) {
          expect(
            slot.scheduledAt.hour,
            inInclusiveRange(1, 3),
            reason: 'seed $seed: ${slot.scheduledAt} outside 01:00–04:00',
          );
        }
      }
    });
  });

  // ── DST, fall back ──────────────────────────────────────────────────────────
  // America/New_York repeats 01:00–02:00 on Sunday 1 November 2026.

  group('fall-back day (New York, 2026-11-01)', () {
    setUp(() => useZone('America/New_York'));

    test('a 0→3 window stays inside the window and repeats wall clocks', () {
      final now = tz.TZDateTime(tz.local, 2026, 10, 31, 12);
      final slots = slotsFor(
        now: now,
        startHour: 0,
        endHour: 3,
        frequency: 5,
        activeDays: {7},
      );
      final sunday = onDay(slots, 11, 1);
      expect(sunday, hasLength(5), reason: 'schedule was ${clock(sunday)}');
      for (final slot in sunday) {
        expect(
          slot.scheduledAt.hour,
          inInclusiveRange(0, 2),
          reason: 'slot ${slot.scheduledAt} outside 00:00–03:00',
        );
      }
    });

    test('the repeated hour never produces two alarms at the same instant', () {
      final now = tz.TZDateTime(tz.local, 2026, 10, 31, 12);
      final slots = slotsFor(
        now: now,
        startHour: 0,
        endHour: 3,
        frequency: 6,
        activeDays: {7},
      );
      final sunday = onDay(slots, 11, 1);
      final instants = [
        for (final slot in sunday) slot.scheduledAt.millisecondsSinceEpoch,
      ];
      expect(
        instants.toSet().length,
        instants.length,
        reason: 'two slots share an instant: ${clock(sunday)}',
      );
      for (var i = 1; i < sunday.length; i++) {
        expect(
          sunday[i].scheduledAt.isAfter(sunday[i - 1].scheduledAt),
          isTrue,
          reason: 'slots not strictly ordered: ${clock(sunday)}',
        );
      }
    });
  });

  // ── Calendar days across a DST change ──────────────────────────────────────
  // `now.add(Duration(days: n))` is real time, so near midnight it can land on
  // the wrong local date: the run then skips the transition day or schedules it
  // twice. Each target day must come from local midnight of the calendar date.

  group('calendar days across a DST change', () {
    setUp(() => useZone('America/New_York'));

    DateTime dayOf(ScheduledSlot slot) => DateTime(
      slot.scheduledAt.year,
      slot.scheduledAt.month,
      slot.scheduledAt.day,
    );

    void expectConsecutiveDays(
      List<ScheduledSlot> slots,
      DateTime first, {
      int? days,
    }) {
      final unique = slots.map(dayOf).toSet().toList()..sort();
      expect(unique.first, first, reason: 'first day was ${unique.first}');
      expect(
        unique,
        hasLength(days ?? NotificationScheduler.daysToSchedule),
        reason: 'days covered: $unique',
      );
      for (var i = 1; i < unique.length; i++) {
        expect(
          unique[i].difference(unique[i - 1]).inDays,
          1,
          reason: 'gap between ${unique[i - 1]} and ${unique[i]}',
        );
      }
    }

    test('the day before fall-back, run just after midnight: no repeated day', () {
      // 00:30 on Sat 31 Oct 2026; +24 h lands at 23:30 the *same* date, so the
      // old code turned day 2 into a second copy of 1 November.
      final now = tz.TZDateTime(tz.local, 2026, 10, 31, 0, 30);
      final slots = slotsFor(now: now, startHour: 9, endHour: 17, frequency: 2);
      expectConsecutiveDays(slots, DateTime(2026, 10, 31));
      expect(
        slots.where((slot) => dayOf(slot) == DateTime(2026, 11, 1)),
        hasLength(2),
        reason:
            '1 November got ${slots.where((s) => dayOf(s) == DateTime(2026, 11, 1)).length} slots',
      );
      for (final slot in slots.where(
        (s) => dayOf(s) == DateTime(2026, 11, 1),
      )) {
        expect(slot.scheduledAt.hour, inInclusiveRange(9, 16));
      }
    });

    test(
      'the day before spring-forward, run just before midnight: no skipped day',
      () {
        // 23:30 on Sat 7 Mar 2026; +24 h lands at 00:30 on 9 March, so the old
        // code skipped 8 March entirely.
        final now = tz.TZDateTime(tz.local, 2026, 3, 7, 23, 30);
        final slots = slotsFor(
          now: now,
          startHour: 9,
          endHour: 17,
          frequency: 1,
        );
        // Today's 09:00 is already past, so the schedule starts tomorrow.
        expectConsecutiveDays(
          slots,
          DateTime(2026, 3, 8),
          days: NotificationScheduler.daysToSchedule - 1,
        );
        expect(
          slots.where((slot) => dayOf(slot) == DateTime(2026, 3, 8)),
          isNotEmpty,
          reason: 'the DST transition day was skipped',
        );
      },
    );
  });

  // ── Timezone change ─────────────────────────────────────────────────────────

  group('timezone change', () {
    // One absolute instant, two devices: Monday 08:00 in Jakarta, Sunday 21:00
    // in New York.
    final instant = DateTime.utc(2026, 4, 6, 1);

    test('the window is re-anchored to the new zone, not carried over', () {
      // One question keeps the jitter identical in both zones, so any clock
      // difference below is the window anchoring and nothing else.
      useZone('Asia/Jakarta');
      final jakartaNow = tz.TZDateTime.from(instant, tz.local);
      final jakarta = slotsFor(now: jakartaNow, questionIds: const [7]);

      useZone('America/New_York');
      final newYorkNow = tz.TZDateTime.from(instant, tz.local);
      final newYork = slotsFor(now: newYorkNow, questionIds: const [7]);

      expect(jakarta, isNotEmpty);
      expect(newYork, isNotEmpty);

      for (final slot in jakarta) {
        expect(
          slot.scheduledAt.hour,
          inInclusiveRange(9, 16),
          reason: 'Jakarta slot ${slot.scheduledAt} outside 09:00–17:00',
        );
      }
      for (final slot in newYork) {
        expect(
          slot.scheduledAt.hour,
          inInclusiveRange(9, 16),
          reason: 'New York slot ${slot.scheduledAt} outside 09:00–17:00',
        );
      }

      // Same settings, same local clock time — the zone decides the instant.
      expect(
        clock(jakarta).first,
        clock(newYork).first,
        reason: 'local window drifted after the zone change',
      );
      expect(
        jakarta.first.scheduledAt.millisecondsSinceEpoch,
        isNot(newYork.first.scheduledAt.millisecondsSinceEpoch),
      );
    });

    test('no slot from the previous zone is in the past after the switch', () {
      useZone('America/New_York');
      final newYorkNow = tz.TZDateTime.from(instant, tz.local);
      final slots = slotsFor(now: newYorkNow);

      for (final slot in slots) {
        expect(
          slot.scheduledAt.isAfter(instant),
          isTrue,
          reason: 'slot ${slot.scheduledAt} is already past after the switch',
        );
      }
    });
  });

  // ── Hour-window edges ───────────────────────────────────────────────────────

  group('hour-window edges', () {
    setUp(() => useZone('Asia/Jakarta'));

    test('a start == end window schedules nothing', () {
      // Monday 00:05 — the whole 9→9 day is still ahead.
      final now = tz.TZDateTime(tz.local, 2026, 4, 6, 0, 5);
      final slots = slotsFor(
        now: now,
        startHour: 9,
        endHour: 9,
        frequency: 1,
        activeDays: {1},
        questionIds: const [1],
      );
      expect(slots, isEmpty, reason: 'schedule was ${clock(slots)}');
    });

    test('no slot before startHour and none at or after endHour', () {
      for (var seed = 0; seed < 12; seed++) {
        final now = tz.TZDateTime(tz.local, 2026, 4, 6, 0, 5); // Monday
        final slots = slotsFor(
          now: now,
          startHour: 10,
          endHour: 14,
          frequency: 6,
          activeDays: const {1, 2, 3, 4, 5},
          seed: seed,
        );
        expect(slots, isNotEmpty);
        for (final slot in slots) {
          expect(
            slot.scheduledAt.hour,
            inInclusiveRange(10, 13),
            reason: 'seed $seed: ${slot.scheduledAt} outside 10:00–14:00',
          );
        }
      }
    });

    test('an overnight window keeps its wall-clock bounds', () {
      for (var seed = 0; seed < 8; seed++) {
        final now = tz.TZDateTime(tz.local, 2026, 4, 6, 12); // Monday noon
        final slots = slotsFor(
          now: now,
          startHour: 23,
          endHour: 2,
          frequency: 4,
          activeDays: const {1, 2, 3, 4, 5, 6, 7},
          seed: seed,
        );
        expect(slots, isNotEmpty);
        for (final slot in slots) {
          expect(
            const {23, 0, 1}.contains(slot.scheduledAt.hour),
            isTrue,
            reason: 'seed $seed: ${slot.scheduledAt} outside 23:00–02:00',
          );
        }
      }
    });

    test('slots land on the minute grid, never on the boundary minute', () {
      final now = tz.TZDateTime(tz.local, 2026, 4, 6, 9); // Monday 09:00
      final slots = slotsFor(
        now: now,
        startHour: 9,
        endHour: 12,
        frequency: 1,
        activeDays: {1},
      );
      for (final slot in slots) {
        final minutes = slot.scheduledAt.hour * 60 + slot.scheduledAt.minute;
        expect(minutes, greaterThanOrEqualTo(9 * 60));
        expect(minutes, lessThan(12 * 60));
        expect(slot.scheduledAt.second, 0);
      }
    });
  });

  // ── Inexact alarm fallback ──────────────────────────────────────────────────

  group('inexact alarm fallback', () {
    setUp(() => useZone('Asia/Jakarta'));

    test('granted SCHEDULE_EXACT_ALARM schedules exactly', () {
      expect(
        chooseScheduleMode(canScheduleExact: true),
        AndroidScheduleMode.exactAllowWhileIdle,
      );
    });

    test('denied SCHEDULE_EXACT_ALARM falls back to inexact', () {
      expect(
        chooseScheduleMode(canScheduleExact: false),
        AndroidScheduleMode.inexactAllowWhileIdle,
      );
    });

    test('slots inside the 2-minute registration buffer are dropped', () {
      final now = tz.TZDateTime(tz.local, 2026, 4, 6, 9);
      final slots = slotsFor(
        now: now,
        startHour: 9,
        endHour: 17,
        frequency: 3,
        activeDays: {1},
      );
      for (final slot in slots) {
        expect(
          isSlotStillSchedulable(slot.scheduledAt, now),
          isTrue,
          reason: 'slot ${slot.scheduledAt} is too close to now for an alarm',
        );
      }
    });

    test('isSlotStillSchedulable is strict at the buffer edge', () {
      final now = tz.TZDateTime(tz.local, 2026, 4, 6, 9);
      expect(isSlotStillSchedulable(now, now), isFalse);
      expect(
        isSlotStillSchedulable(now.add(const Duration(minutes: 2)), now),
        isFalse,
      );
      expect(
        isSlotStillSchedulable(
          now.add(const Duration(minutes: 2, seconds: 1)),
          now,
        ),
        isTrue,
      );
    });
  });
}
