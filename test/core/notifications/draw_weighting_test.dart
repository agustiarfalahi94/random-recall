import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:random_recall/core/notifications/draw_weighting.dart';
import 'package:random_recall/core/notifications/notification_scheduler.dart';
import 'package:random_recall/models/question_practice.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

// The reminder draw used to be uniform: any card not used this week was equally
// likely. It now leans toward cards the user got wrong (or never answered) and
// away from cards answered correctly a moment ago. Two things have to stay true
// or the change is a regression:
//
//   1. A user with no history gets exactly the old behaviour, seed for seed.
//   2. The bias never outranks the existing rules (no repeat in a day, prefer
//      cards unused this week) — it only decides inside the pool they produce.

QuestionPractice practice({
  int id = 1,
  DateTime? lastAnsweredAt,
  bool? lastWasCorrect,
  int total = 1,
  int correct = 1,
}) {
  return QuestionPractice(
    questionId: id,
    lastAnsweredAt: lastAnsweredAt,
    lastWasCorrect: lastWasCorrect,
    totalAnswers: total,
    correctAnswers: correct,
  );
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  final now = DateTime(2026, 12, 4, 9);

  DateTime ago(Duration d) => now.subtract(d);

  group('questionDrawWeight', () {
    test('a never-answered card gets the highest weight', () {
      expect(questionDrawWeight(null, now: now), kNeverAnsweredWeight);
      expect(
        questionDrawWeight(practice(lastAnsweredAt: null), now: now),
        kNeverAnsweredWeight,
      );
    });

    test('a wrong last answer outranks everything', () {
      expect(
        questionDrawWeight(
          practice(
            lastAnsweredAt: ago(const Duration(hours: 2)),
            lastWasCorrect: false,
          ),
          now: now,
        ),
        kLastAnswerWrongWeight,
      );
    });

    test('a correct last answer weighs less the more recently it happened', () {
      double weightHoursAgo(int hours) => questionDrawWeight(
        practice(
          lastAnsweredAt: ago(Duration(hours: hours)),
          lastWasCorrect: true,
        ),
        now: now,
      );

      final fresh = weightHoursAgo(2);
      final days3 = weightHoursAgo(24 * 5);
      final days30 = weightHoursAgo(24 * 30);

      expect(fresh, lessThan(days3));
      expect(days3, lessThan(days30));
      expect(fresh, lessThan(kNeverAnsweredWeight));
      expect(days30, lessThan(kNeverAnsweredWeight));
    });

    test('a long strong record is damped further', () {
      final withoutRecord = questionDrawWeight(
        practice(
          lastAnsweredAt: ago(const Duration(days: 5)),
          lastWasCorrect: true,
          total: 2,
          correct: 2,
        ),
        now: now,
      );
      final withRecord = questionDrawWeight(
        practice(
          lastAnsweredAt: ago(const Duration(days: 5)),
          lastWasCorrect: true,
          total: 8,
          correct: 8,
        ),
        now: now,
      );
      expect(withRecord, lessThan(withoutRecord));
    });

    test('a bad record is not damped', () {
      final weak = questionDrawWeight(
        practice(
          lastAnsweredAt: ago(const Duration(days: 5)),
          lastWasCorrect: true,
          total: 8,
          correct: 3,
        ),
        now: now,
      );
      final neutral = questionDrawWeight(
        practice(
          lastAnsweredAt: ago(const Duration(days: 5)),
          lastWasCorrect: true,
          total: 2,
          correct: 1,
        ),
        now: now,
      );
      expect(weak, neutral);
    });
  });

  group('pickWeighted', () {
    test('an empty candidate list returns null', () {
      expect(
        pickWeighted(
          candidates: const [],
          practice: const {},
          rng: Random(1),
          now: now,
        ),
        isNull,
      );
    });

    test('an even pool consumes one nextInt, exactly like the old draw', () {
      // Every candidate equally weighted — the pick must be indistinguishable
      // from `candidates[rng.nextInt(n)]`, which is what shipped before.
      final candidates = [11, 22, 33, 44, 55];
      for (var seed = 0; seed < 5; seed++) {
        final weighted = pickWeighted(
          candidates: candidates,
          practice: const {},
          rng: Random(seed),
          now: now,
        );
        final uniform = candidates[Random(seed).nextInt(candidates.length)];
        expect(weighted, uniform, reason: 'seed $seed diverged');
      }
    });

    test(
      'a card answered wrong recently beats one answered right recently',
      () {
        final history = {
          1: practice(
            id: 1,
            lastAnsweredAt: ago(const Duration(hours: 2)),
            lastWasCorrect: true,
          ),
          2: practice(
            id: 2,
            lastAnsweredAt: ago(const Duration(hours: 1)),
            lastWasCorrect: false,
          ),
        };
        final rng = Random(7);
        final counts = {1: 0, 2: 0};
        for (var i = 0; i < 500; i++) {
          final picked = pickWeighted(
            candidates: const [1, 2],
            practice: history,
            rng: rng,
            now: now,
          )!;
          counts[picked] = counts[picked]! + 1;
        }
        expect(
          counts[2]!,
          greaterThan(counts[1]! * 2),
          reason: 'wrong card should dominate: $counts',
        );
      },
    );

    test('an unknown question id in the history map is ignored', () {
      final picked = pickWeighted(
        candidates: const [4],
        practice: {99: practice(id: 99, lastWasCorrect: false)},
        rng: Random(3),
        now: now,
      );
      expect(picked, 4);
    });
  });

  group('scheduler draw', () {
    List<ScheduledSlot> slots({
      required Map<int, QuestionPractice> history,
      required int seed,
      int frequency = 1,
      List<int> ids = const [1, 2, 3],
    }) {
      final tzNow = tz.TZDateTime(tz.local, 2026, 12, 4, 7);
      return NotificationScheduler.computeSlots(
        randomAnytime: false,
        startHour: 9,
        endHour: 17,
        frequency: frequency,
        activeDays: const {1, 2, 3, 4, 5, 6, 7},
        now: tzNow,
        questionIds: ids,
        practiceHistory: history,
        random: Random(seed),
      );
    }

    setUp(() => tz.setLocalLocation(tz.getLocation('Asia/Jakarta')));

    test('no history of any kind produces the same schedule as before', () {
      // Two equal-weight histories: an empty map, and one where every card was
      // answered right three days ago (all weights equal, so still uniform).
      final empty = slots(history: const {}, seed: 5);
      final even = slots(
        history: {
          for (final id in [1, 2, 3])
            id: practice(
              id: id,
              lastAnsweredAt: now.subtract(const Duration(days: 3)),
              lastWasCorrect: true,
            ),
        },
        seed: 5,
      );

      expect(empty, isNotEmpty);
      expect(
        [for (final s in even) s.questionId],
        [for (final s in empty) s.questionId],
        reason: 'equal weights must not change the draw',
      );
    });

    test('a card answered wrong this morning is preferred on repeat days', () {
      // Three cards, one reminder a day, eight days: the first three days give
      // each card its turn. After that the pool is a week-repeat, and this is
      // where the weighting is allowed to speak.
      final history = {
        1: practice(
          id: 1,
          lastAnsweredAt: now.subtract(const Duration(hours: 3)),
          lastWasCorrect: true,
        ),
        2: practice(
          id: 2,
          lastAnsweredAt: now.subtract(const Duration(hours: 4)),
          lastWasCorrect: true,
        ),
        3: practice(
          id: 3,
          lastAnsweredAt: now.subtract(const Duration(hours: 5)),
          lastWasCorrect: false,
          total: 4,
          correct: 1,
        ),
      };
      final drawn = slots(history: history, seed: 11);
      final repeats = drawn
          .map((s) => s.questionId)
          .where((id) => id == 3)
          .length;
      final correctRecent = drawn
          .map((s) => s.questionId)
          .where((id) => id == 1 || id == 2)
          .length;
      expect(
        repeats,
        greaterThan(2),
        reason:
            'the wrong card should recur beyond its first turn: '
            '${drawn.map((s) => s.questionId).toList()}',
      );
      expect(repeats, greaterThan(correctRecent / 2));
    });

    test('weighting never puts the same card twice in one day', () {
      final history = {
        3: practice(
          id: 3,
          lastAnsweredAt: now.subtract(const Duration(hours: 1)),
          lastWasCorrect: false,
        ),
      };
      final drawn = slots(history: history, seed: 2, frequency: 3);
      final byDay = <String, List<int>>{};
      for (final slot in drawn) {
        final key = '${slot.scheduledAt.month}-${slot.scheduledAt.day}';
        byDay.putIfAbsent(key, () => []).add(slot.questionId);
      }
      for (final entry in byDay.entries) {
        expect(
          entry.value.toSet().length,
          entry.value.length,
          reason: '${entry.key} repeated a card: ${entry.value}',
        );
      }
    });
  });
}
