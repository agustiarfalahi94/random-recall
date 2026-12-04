import 'dart:math';

import '../../models/question_practice.dart';

/// Bias for the reminder draw, kept pure so the rule can be asserted without a
/// database, a clock or a platform channel.
///
/// The scheduler still prefers questions that were not used this week, and
/// still refuses to repeat one within a day — those rules decide *which pool*
/// a question is drawn from. This weight only decides **who wins inside that
/// pool**, using the practice history that `score_records` already holds:
///
///  * never answered → highest weight, so a brand-new card gets its turn;
///  * answered wrong last → same highest weight, because a card you just got
///    wrong is exactly the card you need to see again;
///  * answered right last → weight grows with the days since that answer, so a
///    card you just answered correctly stops crowding the next schedule while a
///    card you last got right three weeks ago comes back;
///  * a question with a strong record (≥ 5 answers, ≥ 80% correct) is damped
///    further: it has clearly landed.
///
/// This is not a due-date schedule. Nothing here reads a per-card interval,
/// because the app does not store one yet — it is a recency-and-accuracy tilt,
/// sized so that it behaves exactly like the old uniform random draw for a
/// user with no practice history at all.
const double kNeverAnsweredWeight = 3.0;
const double kLastAnswerWrongWeight = 3.0;

/// Weight for one question. Higher means "more likely to be picked".
double questionDrawWeight(QuestionPractice? practice, {required DateTime now}) {
  final last = practice?.lastAnsweredAt;
  if (practice == null || last == null) return kNeverAnsweredWeight;

  // A wrong last answer outranks everything, including a long absence: the card
  // is both forgotten and known to be weak.
  if (practice.lastWasCorrect == false) return kLastAnswerWrongWeight;

  final days = now.difference(last).inMinutes / (60 * 24);
  var weight = switch (days) {
    < 1 => 0.5,
    < 3 => 1.0,
    < 7 => 1.5,
    < 21 => 2.0,
    _ => 2.5,
  };

  if (practice.totalAnswers >= 5 && practice.correctRate >= 0.8) {
    weight *= 0.7;
  }
  return weight;
}

/// Picks one id from [candidates] using [practice] as the bias.
///
/// When every candidate carries the same weight (the common case: a new user,
/// or the first pass through a pool) this consumes exactly one `nextInt`, which
/// is what makes the weighted draw byte-for-byte identical to the old uniform
/// pick for a seeded test. Returns null only for an empty candidate list.
int? pickWeighted({
  required List<int> candidates,
  required Map<int, QuestionPractice> practice,
  required Random rng,
  required DateTime now,
}) {
  if (candidates.isEmpty) return null;

  final weights = <double>[
    for (final id in candidates) questionDrawWeight(practice[id], now: now),
  ];

  final uniform = weights.every((w) => w == weights.first);
  if (uniform) return candidates[rng.nextInt(candidates.length)];

  var total = 0.0;
  for (final w in weights) {
    total += w;
  }
  var roll = rng.nextDouble() * total;
  for (var i = 0; i < candidates.length; i++) {
    roll -= weights[i];
    if (roll < 0) return candidates[i];
  }
  // Floating-point residue only — the last candidate is the correct fallback.
  return candidates.last;
}
