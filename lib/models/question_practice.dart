/// What the app knows about one question's practice history.
///
/// Deliberately small and read-only: it is derived from the existing
/// `score_records` rows, so nothing new is stored, nothing new is synced, and a
/// question that predates this change simply arrives with no history.
class QuestionPractice {
  final int questionId;

  /// When this question was last answered, or null when it never was.
  final DateTime? lastAnsweredAt;

  /// Whether the most recent answer was correct. Null when the last answer is
  /// older than the recent-answers window the caller read, or when the question
  /// was never answered — both mean "don't optimise around the last result".
  final bool? lastWasCorrect;

  final int totalAnswers;
  final int correctAnswers;

  const QuestionPractice({
    required this.questionId,
    this.lastAnsweredAt,
    this.lastWasCorrect,
    this.totalAnswers = 0,
    this.correctAnswers = 0,
  });

  /// Fraction of this question's answers that were correct (0 when unanswered).
  double get correctRate =>
      totalAnswers == 0 ? 0 : correctAnswers / totalAnswers;

  @override
  String toString() =>
      'QuestionPractice(id: $questionId, last: $lastAnsweredAt, '
      'lastCorrect: $lastWasCorrect, $correctAnswers/$totalAnswers)';
}
