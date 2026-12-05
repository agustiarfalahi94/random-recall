import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:random_recall/core/notifications/notification_scheduler.dart';
import 'package:random_recall/core/notifications/review_schedule.dart';
import 'package:random_recall/models/question_practice.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

// Every card now carries a review interval, derived from the answers already in
// `score_records` (nothing new is stored). Three things have to hold or the claim
// "cards come back when they are due" is still cosmetic:
//
//   1. The ladder demonstrably moves a card further out the more often it was
//      recalled, and drops it back after a wrong answer.
//   2. No step outlives one pass through the collection. A 75-day interval in a
//      50-card deck at 3 a day is four passes of being skipped and backfilled —
//      the cap turns that into "due by its turn", which is the whole point.
//   3. The draw picks due cards before cards that are not due yet, and still
//      fills the user's daily count when there are not enough due cards.
//   4. Due-ness is re-read for each day of the window, so a card that comes due
//      mid-week leads its own day instead of being judged against the build
//      time for the whole week.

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

    test('a cap shortens a long step but never lengthens a short one', () {
      expect(reviewIntervalDays(6, maxDays: 16), 16);
      expect(reviewIntervalDays(5, maxDays: 16), 16); // 35 → 16
      expect(reviewIntervalDays(3, maxDays: 2), 2); // 7 → 2
      expect(reviewIntervalDays(0, maxDays: 1), 1);
      expect(reviewIntervalDays(1, maxDays: 75), 1); // already shorter
    });
  });

  group('reviewIntervalCap', () {
    test('one pass through the collection, in whole days', () {
      expect(reviewIntervalCap(cardCount: 50, dailyCount: 3), 16); // 16.67
      expect(reviewIntervalCap(cardCount: 10, dailyCount: 3), 3);
      expect(reviewIntervalCap(cardCount: 5, dailyCount: 3), 1);
      expect(reviewIntervalCap(cardCount: 2, dailyCount: 1), 2);
    });

    test('a collection smaller than the daily count still gets a day', () {
      expect(reviewIntervalCap(cardCount: 1, dailyCount: 3), 1);
      expect(reviewIntervalCap(cardCount: 0, dailyCount: 3), 1);
    });

    test('the cap never exceeds the longest rung of the ladder', () {
      expect(reviewIntervalCap(cardCount: 5000, dailyCount: 1), 75);
    });

    test('an impossible daily count falls back to the raw ladder', () {
      expect(reviewIntervalCap(cardCount: 50, dailyCount: 0), 75);
      expect(reviewIntervalCap(cardCount: 50, dailyCount: -1), 75);
    });

    test('a capped deck cannot hold a mastered card past one pass', () {
      // 50 cards at 3 a day is a 16-day pass. A card with six right answers in a
      // row and no answer for 17 days would sit out four more passes on the raw
      // ladder; capped, it is already due.
      final mastered = card(
        lastAnsweredAt: ago(const Duration(days: 17)),
        streak: 6,
        total: 6,
        correct: 6,
      );
      final cap = reviewIntervalCap(cardCount: 50, dailyCount: 3);
      expect(isReviewDue(mastered, now), isFalse);
      expect(isReviewDue(mastered, now, maxDays: cap), isTrue);
      expect(reviewDueAt(mastered, maxDays: cap), ago(const Duration(days: 1)));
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

    Map<String, List<int>> byDay(List<ScheduledSlot> drawn) {
      final out = <String, List<int>>{};
      for (final slot in drawn) {
        out
            .putIfAbsent(
              '${slot.scheduledAt.month}-${slot.scheduledAt.day}',
              () => [],
            )
            .add(slot.questionId);
      }
      return out;
    }

    test('a due card outranks an equally weighted card that is not due', () {
      // Nine cards at one a day caps the ladder at nine days, and one slot a day
      // means the day can be filled without ever touching a card that is not
      // due. Cards 1 and 2 are the same age and carry the same damped weight
      // (0.7: a strong record), and differ only on the ladder: card 2 is on a
      // one-day step and is due, card 1 has six right answers in a row so its
      // nine-day (capped) step keeps it out of the due pool all week. The other
      // seven cards are not due either.
      final history = {
        1: card(
          id: 1,
          lastAnsweredAt: ago(const Duration(days: 2)),
          streak: 6,
          total: 6,
          correct: 6,
        ),
        2: card(
          id: 2,
          lastAnsweredAt: ago(const Duration(days: 2)),
          streak: 1,
          total: 6,
          correct: 5,
        ),
        for (final id in [3, 4, 5, 6, 7, 8, 9])
          id: card(
            id: id,
            lastAnsweredAt: ago(const Duration(days: 1)),
            streak: 6,
            total: 6,
            correct: 6,
          ),
      };
      const ids = [1, 2, 3, 4, 5, 6, 7, 8, 9];
      final drawn = slots(history: history, seed: 4, ids: ids);
      expect(drawn, isNotEmpty);
      for (final entry in byDay(drawn).entries) {
        expect(
          entry.value.first,
          2,
          reason:
              'day ${entry.key} led with a card that was not due: '
              '${entry.value}',
        );
      }
      expect(
        drawn.map((s) => s.questionId).toSet(),
        {2},
        reason:
            'one slot a day is filled by the due card, so the not-due cards are '
            'never reached — being topped up is not the same as being preferred',
      );
    });

    test('the daily count is topped up when fewer cards are due', () {
      // Nine cards at three a day caps the ladder at three days. Card 1 is due;
      // the other eight were answered yesterday on a three-day step, so they
      // are not — every active day must still carry three slots.
      final history = {
        1: card(id: 1, lastAnsweredAt: ago(const Duration(days: 2)), streak: 1),
        for (final id in [2, 3, 4, 5, 6, 7, 8, 9])
          id: card(
            id: id,
            lastAnsweredAt: ago(const Duration(days: 1)),
            streak: 4,
            total: 4,
            correct: 4,
          ),
      };
      final drawn = slots(
        history: history,
        seed: 9,
        frequency: 3,
        ids: const [1, 2, 3, 4, 5, 6, 7, 8, 9],
      );
      final days = byDay(drawn);
      expect(days, isNotEmpty);
      for (final entry in days.entries) {
        expect(
          entry.value,
          hasLength(3),
          reason: 'day ${entry.key} was short: ${entry.value}',
        );
      }
    });

    test('the due card leads the day it is scheduled on', () {
      // Six cards at two a day caps the ladder at three days. Card 1 was last
      // seen four days ago, so it is due when the first day is built (the draw
      // runs at 07:00, before the `now` used elsewhere in this file); the other
      // five were answered yesterday, so they are not due yet — though they come
      // due later in the week, which is why only the first day is asserted.
      final history = {
        1: card(
          id: 1,
          lastAnsweredAt: ago(const Duration(days: 4)),
          streak: 5,
          total: 5,
          correct: 5,
        ),
        for (final id in [2, 3, 4, 5, 6])
          id: card(
            id: id,
            lastAnsweredAt: ago(const Duration(days: 1)),
            streak: 5,
            total: 5,
            correct: 5,
          ),
      };
      const ids = [1, 2, 3, 4, 5, 6];
      final drawn = slots(history: history, seed: 1, frequency: 2, ids: ids);
      final days = byDay(drawn);
      expect(days, isNotEmpty);
      expect(
        days.values.first.first,
        1,
        reason:
            'the first day did not lead with the due card: '
            '${days.values.first}',
      );
      for (final entry in days.entries) {
        expect(entry.value, hasLength(2));
      }
    });

    test('a card that comes due during the week leads its own day', () {
      // Nine cards at one a day caps the ladder at nine days. Card 1 is on a
      // three-day step and was answered today, so it comes due on the fifth day
      // of the window; the other eight were answered two days ago on a nine-day
      // step and are not due at all this week. Judging every day against the
      // build time would leave card 1 not-due for the whole week, and its own
      // day would be topped up with the heavier cards instead.
      final history = {
        1: card(
          id: 1,
          lastAnsweredAt: ago(const Duration(hours: 14)),
          streak: 2,
          total: 2,
          correct: 2,
        ),
        for (final id in [2, 3, 4, 5, 6, 7, 8, 9])
          id: card(
            id: id,
            lastAnsweredAt: ago(const Duration(days: 2)),
            streak: 6,
            total: 6,
            correct: 6,
          ),
      };
      const ids = [1, 2, 3, 4, 5, 6, 7, 8, 9];
      final drawn = slots(history: history, seed: 5, ids: ids);
      final days = byDay(drawn);
      expect(days.keys, hasLength(NotificationScheduler.daysToSchedule));
      final dueDay = days.keys.elementAt(4);
      expect(
        days[dueDay],
        [1],
        reason:
            'the day the card came due was topped up instead: '
            '${days[dueDay]}',
      );
    });

    test('a card held past the cap is drawn on the first day', () {
      // Six cards at two a day caps the ladder at three days. Card 1 has six
      // right answers in a row and was answered four days ago: the raw 75-day
      // rung would keep it out of the due pool entirely, the capped one does not.
      final history = {
        1: card(
          id: 1,
          lastAnsweredAt: ago(const Duration(days: 4)),
          streak: 6,
          total: 6,
          correct: 6,
        ),
        for (final id in [2, 3, 4, 5, 6])
          id: card(
            id: id,
            lastAnsweredAt: ago(const Duration(days: 1)),
            streak: 6,
            total: 6,
            correct: 6,
          ),
      };
      const ids = [1, 2, 3, 4, 5, 6];
      final drawn = slots(history: history, seed: 7, frequency: 2, ids: ids);
      final days = byDay(drawn);
      expect(days.values.first.first, 1);
      expect(
        drawn.map((s) => s.questionId).toSet().contains(1),
        isTrue,
        reason: 'the capped card must appear in the plan at all',
      );
    });

    test('a full ladder of long intervals still fills every active day', () {
      // Nine cards at two a day caps the ladder at four days, and every card was
      // answered correctly six times three days ago — none is due, so the
      // schedule must fall back to the old pools rather than emit an empty week.
      final history = {
        for (final id in [1, 2, 3, 4, 5, 6, 7, 8, 9])
          id: card(
            id: id,
            lastAnsweredAt: ago(const Duration(days: 3)),
            streak: 6,
            total: 6,
            correct: 6,
          ),
      };
      final drawn = slots(
        history: history,
        seed: 3,
        frequency: 2,
        ids: const [1, 2, 3, 4, 5, 6, 7, 8, 9],
      );
      expect(drawn, hasLength(NotificationScheduler.daysToSchedule * 2));
    });
  });
}
