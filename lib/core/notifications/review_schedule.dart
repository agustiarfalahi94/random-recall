import '../../models/question_practice.dart';

/// Per-card review intervals, derived from answers the app already keeps.
///
/// Nothing is stored per card. A card's due date is recomputed from
/// `score_records` every time the reminder draw runs: the run of correct answers
/// in a row picks a step on the ladder, and that step is added to the moment of
/// the last answer. Three consequences are the reason the interval is not a
/// column on `questions`:
///
///  * no schema change and no sync mapping — the answer history is already
///    backed up and restored in full, so a restore on a new phone reproduces the
///    same due dates with no defaulting code;
///  * undo is free — deleting the newest `score_records` row moves the card back
///    down the ladder on the next read, because the ladder is the history;
///  * two devices cannot disagree, because neither of them stores a schedule.
///
/// The ladder roughly doubles each step, which is the shape that makes a
/// memorised card cost less and less of the user's day while still coming back
/// before it is forgotten:
///
/// | Correct in a row | Next review |
/// |---|---|
/// | 0 (wrong, or never answered) | 1 day |
/// | 1 | 1 day |
/// | 2 | 3 days |
/// | 3 | 7 days |
/// | 4 | 16 days |
/// | 5 | 35 days |
/// | 6 or more | 75 days |
///
/// The ladder is not used raw: a long step is only worth having if the card
/// actually comes round again inside it. With 50 cards at 3 a day one pass
/// through the collection takes 16 days, so a 75-day step would hold a card out
/// of the draw for five passes — every one of its turns is filled by a top-up
/// instead, which is the opposite of what a schedule is for. [reviewIntervalCap]
/// shortens every step so no card can be pushed past its turn.
const List<int> kReviewIntervalDays = <int>[1, 3, 7, 16, 35, 75];

/// Days until a card with [consecutiveCorrect] right answers in a row is due.
///
/// A streak of 0 (the last answer was wrong, or there is no history) still gets
/// one day: the card is due tomorrow morning, not the same minute, so a wrong
/// answer cannot loop the same card through today's remaining slots.
///
/// [maxDays] caps the step — see [reviewIntervalCap]. Omitted (null) means the
/// raw ladder, which is what the ladder tests and any caller without a
/// collection size to hand should use.
int reviewIntervalDays(int consecutiveCorrect, {int? maxDays}) {
  final step = consecutiveCorrect <= 1 ? 0 : consecutiveCorrect - 1;
  final days =
      kReviewIntervalDays[step.clamp(0, kReviewIntervalDays.length - 1)];
  if (maxDays == null) return days;
  return days < maxDays ? days : maxDays;
}

/// The longest interval worth using for a collection this size.
///
/// One pass through `cardCount` cards at `dailyCount` a day takes
/// `cardCount / dailyCount` days, so a step longer than that guarantees the card
/// misses its turn: the daily draw runs out of due cards, tops the day up from
/// whatever is left, and the long-interval card is only reached by that top-up.
/// Capping at the whole-day length of one pass keeps every card due by the time
/// its turn comes round — it can arrive early, never late.
///
/// Deliberately uses the daily count the user set, not the number of active
/// days: a user who only wants reminders three days a week has a longer true
/// cycle, so the cap here lands shorter than needed. Shorter only ever makes a
/// card due sooner, which the weekly rule already handles.
int reviewIntervalCap({required int cardCount, required int dailyCount}) {
  if (cardCount <= 0) return 1;
  if (dailyCount <= 0) return kReviewIntervalDays.last;
  return (cardCount ~/ dailyCount).clamp(1, kReviewIntervalDays.last);
}

/// When [practice] next falls due, or null when it is due already.
///
/// Null means "no schedule to wait for": the card was never answered, so it
/// should be in the draw now.
DateTime? reviewDueAt(QuestionPractice? practice, {int? maxDays}) {
  final last = practice?.lastAnsweredAt;
  if (practice == null || last == null) return null;
  return last.add(
    Duration(
      days: reviewIntervalDays(practice.consecutiveCorrect, maxDays: maxDays),
    ),
  );
}

/// Whether [practice] has come round again at [now].
bool isReviewDue(QuestionPractice? practice, DateTime now, {int? maxDays}) {
  final due = reviewDueAt(practice, maxDays: maxDays);
  return due == null || !now.isBefore(due);
}
