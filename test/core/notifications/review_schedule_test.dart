import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:random_recall/core/notifications/notification_scheduler.dart';
import 'package:random_recall/core/notifications/review_schedule.dart';
import 'package:random_recall/models/question_practice.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

// Every card now carries a review interval, derived from the answers already in
// `score_records` (nothing new is stored). Two things have to hold or the claim
// "cards come back when they are due" is still cosmetic:
//
//   1. The ladder demonstrably moves a card further out the more often it was
//      recalled, and drops it back after a wrong answer.
//   2. The draw picks due cards before cards that are not due yet, even when the
//      weighting favours the not-due one, and still fills the user's daily count
//      when there are not enough due cards.

QuestionPractice card({
  int id = 1,
  DateTime? lastAnsweredAt,
  int streak = 1,
  int total = 1,
  int correct = 1,
  bool? lastWasCorrect = true,
}) {
  return QuestionPractice(
    questionId: id,
    lastAnsweredAt: lastAnsweredAt,
    lastWasCorrect: lastWasCorrect,
    totalAnswers: total,
    correctAnswers: correct,
    consecutiveCorrect: streak,
  );
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  final now = DateTime(2026, 12, 4, 9);

  DateTime ago(Duration d) => now.subtract(d);

  group('reviewIntervalDays', () {
    test('the ladder doubles out to 75 days', () {
      expect(
        [for (var i = 0; i <= 7; i++) reviewIntervalDays(i)],
        [1, 1, 3, 7, 16, 35, 75, 75],
      );
    });

    test('a negative or absurd streak cannot escape the ladder', () {
      expect(reviewIntervalDays(-4), 1);
      expect(reviewIntervalDays(1000), 75);
    });

    test('the interval never shrinks as the streak grows', () {
      for (var i = 0; i < 12; i++) {
        expect(
          reviewIntervalDays(i + 1),
          greaterThanOrEqualTo(reviewIntervalDays(i)),
        );
      }
    });
  });

  group('reviewDueAt / isReviewDue', () {
    test('a never-answered card is due now', () {
      expect(reviewDueAt(null), isNull);
      expect(reviewDueAt(card(lastAnsweredAt: null)), isNull);
      expect(isReviewDue(null, now), isTrue);
      expect(isReviewDue(card(lastAnsweredAt: null), now), isTrue);
    });

    test('a card answered wrong is due the next day, not the same minute', () {
      final wrongMinutesAgo = card(
        lastAnsweredAt: ago(const Duration(minutes: 5)),
        streak: 0,
      );
      expect(isReviewDue(wrongMinutesAgo, now), isFalse);
      expect(
        isReviewDue(wrongMinutesAgo, now.add(const Duration(days: 1))),
        isTrue,
      );
    });

    test('a three-in-a-row card waits a week', () {
      final strong = card(
        lastAnsweredAt: ago(const Duration(days: 7)),
        streak: 3,
        total: 3,
        correct: 3,
      );
      expect(
        isReviewDue(strong, ago(const Duration(days: 6, hours: 23))),
        isFalse,
      );
      expect(isReviewDue(strong, now), isTrue);
    });

    test('a wrong answer drops a well-known card back to one day', () {
      final forgotten = card(
        lastAnsweredAt: ago(const Duration(days: 2)),
        streak: 0,
        total: 9,
        correct: 8,
        lastWasCorrect: false,
      );
      expect(isReviewDue(forgotten, now), isTrue);
      expect(reviewDueAt(forgotten), ago(const Duration(days: 1)));
    });
  });

  group('scheduler draw order', () {
    setUp(() => tz.setLocalLocation(tz.getLocation('Asia/Jakarta')));

    // Built inside the helper: a group body runs at declaration time, before
    // setUpAll has loaded the zone data, so `tz.local` is not usable there.
    List<ScheduledSlot> slots({
      required Map<int, QuestionPractice> history,
      required int seed,
      int frequency = 1,
      List<int> ids = const [1, 2, 3],
    }) {
      return NotificationScheduler.computeSlots(
        randomAnytime: false,
        startHour: 9,
        endHour: 17,
        frequency: frequency,
        activeDays: const {1, 2, 3, 4, 5, 6, 7},
        now: tz.TZDateTime(tz.local, 2026, 12, 4, 7), // Friday 07:00
        questionIds: ids,
        practiceHistory: history,
        random: Random(seed),
      );
    }

    test('a due card outranks an equally weighted card that is not due', () {
      // Both answered three days ago, so the draw weighting gives them the same
      // weight — only the streak separates them: card 2 is on a 1-day interval
      // and is due, card 1 is on a 7-day interval and is not.
      final history = {
        1: card(
          id: 1,
          lastAnsweredAt: ago(const Duration(days: 3)),
          streak: 3,
          total: 3,
          correct: 3,
        ),
        2: card(
          id: 2,
          lastAnsweredAt: ago(const Duration(days: 3)),
          streak: 1,
          total: 1,
          correct: 1,
        ),
      };
      final drawn = slots(history: history, seed: 4, ids: [1, 2]);
      expect(drawn, isNotEmpty);
      expect(
        {for (final s in drawn) s.questionId},
        {2},
        reason:
            'the not-due card should not appear while a due card is waiting: '
            '${drawn.map((s) => s.questionId).toList()}',
      );
    });

    test('the daily count is topped up when fewer cards are due', () {
      // One due card (wrong this morning is not due yet, so use a 2-day gap) and
      // two cards on longer intervals: every day must still be full.
      final history = {
        1: card(id: 1, lastAnsweredAt: ago(const Duration(days: 2)), streak: 1),
        2: card(
          id: 2,
          lastAnsweredAt: ago(const Duration(days: 2)),
          streak: 4,
          total: 4,
          correct: 4,
        ),
        3: card(
          id: 3,
          lastAnsweredAt: ago(const Duration(days: 2)),
          streak: 6,
          total: 6,
          correct: 6,
        ),
      };
      final drawn = slots(history: history, seed: 9, frequency: 3);
      final byDay = <String, List<int>>{};
      for (final slot in drawn) {
        final key = '${slot.scheduledAt.month}-${slot.scheduledAt.day}';
        byDay.putIfAbsent(key, () => []).add(slot.questionId);
      }
      expect(byDay, isNotEmpty);
      for (final entry in byDay.entries) {
        expect(
          entry.value,
          hasLength(3),
          reason: 'day ${entry.key} was short: ${entry.value}',
        );
        expect(entry.value.toSet(), {1, 2, 3});
      }
    });

    test('the due card leads the day it is scheduled on', () {
      final history = {
        1: card(id: 1, lastAnsweredAt: ago(const Duration(days: 2)), streak: 1),
        2: card(
          id: 2,
          lastAnsweredAt: ago(const Duration(days: 2)),
          streak: 5,
          total: 5,
          correct: 5,
        ),
      };
      final drawn = slots(history: history, seed: 1, frequency: 2, ids: [1, 2]);
      final firstDay = drawn
          .where(
            (s) =>
                s.scheduledAt.month == drawn.first.scheduledAt.month &&
                s.scheduledAt.day == drawn.first.scheduledAt.day,
          )
          .map((s) => s.questionId)
          .toList();
      expect(firstDay.first, 1);
      expect(firstDay.toSet(), {1, 2});
    });

    test('a full ladder of long intervals still fills every active day', () {
      // Every card answered correctly six times in a row three days ago: none is
      // due for 75 days, so the schedule must fall back to the old pools rather
      // than emit an empty week.
      final history = {
        for (final id in [1, 2, 3])
          id: card(
            id: id,
            lastAnsweredAt: ago(const Duration(days: 3)),
            streak: 6,
            total: 6,
            correct: 6,
          ),
      };
      final drawn = slots(history: history, seed: 3, frequency: 2);
      expect(drawn, hasLength(NotificationScheduler.daysToSchedule * 2));
    });
  });
}
