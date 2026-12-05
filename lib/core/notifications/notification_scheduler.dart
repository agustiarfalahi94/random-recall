import 'dart:math';
import 'package:timezone/timezone.dart' as tz;

import '../../models/question_practice.dart';
import 'draw_weighting.dart';
import 'review_schedule.dart';
import 'schedule_mode.dart';

/// A single computed notification slot: when to fire and which question to show.
class ScheduledSlot {
  final tz.TZDateTime scheduledAt;
  final int questionId;
  final int slotIndex;

  const ScheduledSlot({
    required this.scheduledAt,
    required this.questionId,
    required this.slotIndex,
  });
}

/// Pure scheduling logic — no platform channels, no DB, fully unit-testable.
///
/// [computeSlots] takes user settings + available question IDs + current time,
/// and returns every (time, questionId) pair that should be scheduled,
/// with past slots already filtered out.
class NotificationScheduler {
  NotificationScheduler._();

  // Schedule 8 days ahead to ensure a full week coverage even if running late Sunday.
  static const int daysToSchedule = 8;

  /// Computes notification slots for the next [daysToSchedule] days.
  ///
  /// Rules:
  ///   1. Only schedules on [activeDays] (1=Mon … 7=Sun).
  ///   2. Slots are evenly spaced within [startHour, endHour) with small jitter.
  ///   3. No question repeats within the same day.
  ///   4. Questions unused this week are preferred over week-repeats.
  ///   5. A card whose review interval has elapsed is drawn before a card that
  ///      is not due yet (see `review_schedule.dart`). The user's window and
  ///      daily count are unchanged: when there are fewer due cards than slots,
  ///      the rest of the day is topped up from the cards that are not due.
  ///      Intervals are capped at one pass through the collection
  ///      ([reviewIntervalCap]), so a card is never held out past its turn.
  ///   6. Slots whose time has already passed [now] are excluded.
  ///   7. Inside whichever pool rules 4–5 land on, cards answered correctly
  ///      recently are less likely to be picked than cards answered wrong or
  ///      never answered — see `draw_weighting.dart`.
  ///
  /// [practiceHistory] is optional. An empty map means "every card is due and
  /// equally weighted", which reproduces the old uniform draw exactly, so a
  /// brand-new user's schedule is unchanged. [random] can be injected for
  /// deterministic tests.
  static List<ScheduledSlot> computeSlots({
    required bool randomAnytime,
    required int startHour,
    required int endHour,
    required int frequency,
    required Set<int> activeDays,
    required tz.TZDateTime now,
    required List<int> questionIds,
    Map<int, QuestionPractice> practiceHistory = const {},
    Random? random,
  }) {
    if (questionIds.isEmpty || frequency <= 0) return [];

    final rng = random ?? Random();
    final slots = <ScheduledSlot>[];
    final weekUsedIds = <int>{};

    final effectiveStart = randomAnytime ? 0 : startHour;
    final effectiveEnd = randomAnytime ? 23 : endHour;
    // Overnight window (e.g. 11 PM → 2 AM) wraps around midnight.
    final isOvernight = effectiveEnd < effectiveStart;

    // Allow frequency to exceed question count by repeating questions if necessary.
    final dailyFrequency = frequency;

    // No card may be held out longer than one full pass through the collection:
    // past that point it is not scheduled, it is skipped and backfilled.
    final maxIntervalDays = reviewIntervalCap(
      cardCount: questionIds.length,
      dailyCount: dailyFrequency,
    );

    // Walk the calendar, not the clock. `now.add(Duration(days: n))` adds real
    // time, so across a DST change it lands on the wrong local date: +24 h from
    // 23:30 on the day before spring-forward is 00:30 on the day after the
    // transition (the transition day is skipped), and +24 h from 00:30 before
    // fall-back is 23:30 the same date (the day repeats). Stepping a UTC date and
    // rebuilding local midnight from its y/m/d keeps the wall clock — and the
    // window — anchored to the calendar day.
    final firstDay = DateTime.utc(now.year, now.month, now.day);
    for (int dayOffset = 0; dayOffset < daysToSchedule; dayOffset++) {
      final day = firstDay.add(Duration(days: dayOffset));
      final targetDate = tz.TZDateTime(tz.local, day.year, day.month, day.day);
      final weekday = targetDate.weekday; // 1=Mon … 7=Sun

      if (!activeDays.contains(weekday)) continue;

      // Due dates move during the week: a card answered today on a one-day step
      // is due tomorrow, and tomorrow's slots have to see that. Judging every
      // day's draw against `now` froze the due pool at build time, so a card that
      // came due mid-week was "not due" on the very day it should lead — and the
      // recency weight then ranked it *below* the cards it had just overtaken.
      // Anchoring each day to the day being filled (never earlier than `now`) is
      // the safe direction: a card can be counted due up to one window early,
      // never late.
      final drawNow = targetDate.isAfter(now) ? targetDate : now;

      // Pick distinct questions for this day
      final dayUsedIds = <int>{};
      final dayQuestionIds = <int>[];

      for (int slot = 0; slot < dailyFrequency; slot++) {
        final picked = _pickQuestion(
          questionIds,
          weekUsedIds,
          dayUsedIds,
          rng,
          practiceHistory,
          drawNow,
          maxIntervalDays,
        );
        if (picked != null) {
          dayQuestionIds.add(picked);
          dayUsedIds.add(picked);
        }
      }

      weekUsedIds.addAll(dayUsedIds);

      // Window boundaries as instants in the active zone. Both are built from
      // wall-clock fields, so a DST jump inside the window moves the endpoints
      // with the clock instead of skewing them.
      final windowStart = tz.TZDateTime(
        tz.local,
        targetDate.year,
        targetDate.month,
        targetDate.day,
        effectiveStart,
      );

      // Window-end boundary: same day for normal, next day for overnight.
      // Use .add(Duration) instead of day+1 for correct DST/month-boundary handling.
      var windowEnd = tz.TZDateTime(
        tz.local,
        targetDate.year,
        targetDate.month,
        targetDate.day,
        effectiveEnd,
      );
      if (isOvernight) {
        windowEnd = tz.TZDateTime.from(
          windowEnd.add(const Duration(days: 1)),
          tz.local,
        );
      }

      // Spread the notifications evenly across the window, measured in real
      // minutes rather than wall-clock hours: on a spring-forward day a 1→4
      // window is 120 minutes long, not 180, and hour arithmetic would put the
      // last slot past the boundary (04:14 for a 1→4 window).
      final totalMinutes = windowEnd.difference(windowStart).inMinutes;
      // A window with no real length (start == end, or a DST jump that swallowed
      // it) has nothing to spread slots across — emit none rather than one slot
      // jittered back before the window opened (the old 08:59 for a 9→9 window).
      if (totalMinutes <= 0) continue;
      final spacing = totalMinutes / dayQuestionIds.length;

      for (int i = 0; i < dayQuestionIds.length; i++) {
        // Use a deterministic jitter based on the question ID. This prevents the
        // alarm time from "drifting" every time the app reschedules due to a sync.
        final baseOffsetMinutes = (spacing * i).toInt();
        final maxJitter = (spacing * 0.3).toInt().clamp(1, 59);

        // Seed the random with the question ID so the jitter is consistent for this question
        final jitter = Random(dayQuestionIds[i]).nextInt(maxJitter);

        final totalOffset = baseOffsetMinutes + jitter;

        var slotTime = windowStart.add(Duration(minutes: totalOffset));

        // Ensure jitter doesn't push the slot past the window boundary
        if (!slotTime.isBefore(windowEnd)) {
          slotTime = slotTime.subtract(Duration(minutes: jitter + 1));
        }

        // The correction above only moves a slot backwards, so re-check both
        // edges: a slot must land inside [windowStart, windowEnd).
        if (slotTime.isBefore(windowStart) || !slotTime.isBefore(windowEnd)) {
          continue;
        }

        // Skip slots that have already passed today.
        // Buffer of 2 minutes ensures the OS has time to register the alarm.
        if (isSlotStillSchedulable(slotTime, now)) {
          slots.add(
            ScheduledSlot(
              scheduledAt: slotTime,
              questionId: dayQuestionIds[i],
              slotIndex: i,
            ),
          );
        }
      }
    }

    slots.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    // Return only the first 7 days worth of slots (up to max possible alarms)
    return slots.take(100).toList();
  }

  static int? _pickQuestion(
    List<int> all,
    Set<int> weekUsed,
    Set<int> dayUsed,
    Random rng,
    Map<int, QuestionPractice> practice,
    DateTime now,
    int maxIntervalDays,
  ) {
    int? drawFrom(Iterable<int> pool) => pickWeighted(
      candidates: pool.toList(),
      practice: practice,
      rng: rng,
      now: now,
    );

    // The cards whose interval has elapsed come first — that is what makes the
    // schedule per-card instead of a plain rotation. Inside the due group the
    // week/day rules still apply, so a due card is never shown twice in one day.
    final due = all.where(
      (id) => isReviewDue(practice[id], now, maxDays: maxIntervalDays),
    );

    for (final pool in [
      due.where((id) => !weekUsed.contains(id) && !dayUsed.contains(id)),
      due.where((id) => !dayUsed.contains(id)),
    ]) {
      final candidates = pool.toList();
      if (candidates.isNotEmpty) return drawFrom(candidates);
    }

    // Not enough due cards to fill the slot: top up from everything else, so the
    // user's chosen frequency and window are never shortened by the schedule.
    for (final pool in [
      all.where((id) => !weekUsed.contains(id) && !dayUsed.contains(id)),
      all.where((id) => !dayUsed.contains(id)),
    ]) {
      final candidates = pool.toList();
      if (candidates.isNotEmpty) return drawFrom(candidates);
    }

    // Final Fallback: Pool exhausted for today. Return any question from the
    // total pool to satisfy the requested frequency.
    return drawFrom(all) ?? all[rng.nextInt(all.length)];
  }
}
