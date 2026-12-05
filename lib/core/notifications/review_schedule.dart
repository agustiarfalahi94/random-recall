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
const List<int> kReviewIntervalDays = <int>[1, 3, 7, 16, 35, 75];

/// Days until a card with [consecutiveCorrect] right answers in a row is due.
///
/// A streak of 0 (the last answer was wrong, or there is no history) still gets
/// one day: the card is due tomorrow morning, not the same minute, so a wrong
/// answer cannot loop the same card through today's remaining slots.
int reviewIntervalDays(int consecutiveCorrect) {
  final step = consecutiveCorrect <= 1 ? 0 : consecutiveCorrect - 1;
  return kReviewIntervalDays[step.clamp(0, kReviewIntervalDays.length - 1)];
}

/// When [practice] next falls due, or null when it is due already.
///
/// Null means "no schedule to wait for": the card was never answered, so it
/// should be in the draw now.
DateTime? reviewDueAt(QuestionPractice? practice) {
  final last = practice?.lastAnsweredAt;
  if (practice == null || last == null) return null;
  return last.add(
    Duration(days: reviewIntervalDays(practice.consecutiveCorrect)),
  );
}

/// Whether [practice] has come round again at [now].
bool isReviewDue(QuestionPractice? practice, DateTime now) {
  final due = reviewDueAt(practice);
  return due == null || !now.isBefore(due);
}
