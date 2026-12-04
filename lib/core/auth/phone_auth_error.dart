import 'package:firebase_auth/firebase_auth.dart';

/// Why the phone-OTP flow could not proceed, in the terms the screen can say
/// out loud.
///
/// Firebase reports roughly twenty codes here; the screen used to recognise
/// three of them and collapse the rest into "Phone verification failed. Please
/// try again." That sentence is unanswerable: it is shown for a wrong number, a
/// switched-off provider, an exhausted SMS quota and a project with no billing
/// attached alike, and only the first is worth retrying
/// (docs/SESSION_NOTES.md §26).
enum PhoneAuthFailure {
  /// The six digits are wrong, the code expired, or the verification id is
  /// no longer valid.
  invalidCode,

  /// This device asked for too many codes in a short window.
  tooManyRequests,

  /// The project's SMS quota is used up for the day — or, on Android, the
  /// project is not linked to a billing account at all.
  quotaExceeded,

  /// The number already belongs to another account.
  credentialInUse,

  /// Phone sign-in is not enabled in the Firebase project.
  providerDisabled,

  /// Firebase could not prove the request came from this app (Play Integrity
  /// or reCAPTCHA). On a Play install that means the signing certificate the
  /// store re-signed with is not registered in the project.
  appNotVerified,

  /// The number is not a valid one for its country.
  invalidNumber,

  /// No usable network.
  network,

  /// Nothing matched — including the billing case, which Firebase reports as
  /// `unknown` with the real reason only in the message (see
  /// [phoneAuthMessageTag]).
  unknown,
}

/// Maps a `FirebaseAuthException` from either stage of the flow (sending the
/// SMS, or verifying the code) onto something the UI can explain.
///
/// Pure, so the mapping is tested without a platform channel. Unknown codes
/// stay [PhoneAuthFailure.unknown] rather than guessing: a wrong sentence is
/// worse than a generic one.
PhoneAuthFailure classifyPhoneAuthError(FirebaseAuthException e) {
  switch (e.code) {
    case 'invalid-verification-code':
    case 'invalid-verification-id':
    case 'code-expired':
    case 'session-expired':
      return PhoneAuthFailure.invalidCode;
    case 'too-many-requests':
      return PhoneAuthFailure.tooManyRequests;
    case 'quota-exceeded':
      return PhoneAuthFailure.quotaExceeded;
    case 'credential-already-in-use':
    case 'provider-already-linked':
      return PhoneAuthFailure.credentialInUse;
    case 'operation-not-allowed':
    case 'admin-restricted-operation':
      return PhoneAuthFailure.providerDisabled;
    case 'app-not-authorized':
    case 'app-credential-mismatch':
    case 'missing-client-identifier':
    case 'invalid-app-credential':
    case 'captcha-check-failed':
      return PhoneAuthFailure.appNotVerified;
    case 'invalid-phone-number':
      return PhoneAuthFailure.invalidNumber;
    case 'network-request-failed':
      return PhoneAuthFailure.network;
    default:
      return PhoneAuthFailure.unknown;
  }
}

/// The reason Firebase hides inside the message instead of the code.
///
/// Android reports a project with no billing attached as
/// `firebase_auth/unknown` — indistinguishable from any other unmapped failure
/// — with the actual cause only in the message:
/// `An internal error has occurred. [ BILLING_NOT_ENABLED ]`. It also uses bare
/// numeric codes (`Error code:39`) for quota problems. Pulling that token out
/// is what makes the billing case visible in Analytics.
///
/// Only an ALL_CAPS token or a short number is accepted, so a message carrying
/// a phone number, an address or free text can never reach a label: those
/// labels are kept for as long as Crashlytics and Analytics retain data.
String? phoneAuthMessageTag(String? message) {
  if (message == null || message.isEmpty) return null;
  final tag = RegExp(r'\[\s*([A-Z][A-Z0-9_]{2,})\s*\]').firstMatch(message);
  if (tag != null) return tag.group(1);
  final numeric = RegExp(r'[Ee]rror\s+code:\s*(\d{1,3})').firstMatch(message);
  if (numeric != null) return 'ERROR_${numeric.group(1)}';
  return null;
}

/// A stable, low-cardinality label for `sign_in_failed`:
/// `firebase_auth.unknown.BILLING_NOT_ENABLED`, `firebase_auth.invalid-phone-number`.
///
/// Never the message and never the number. The tag is the only part of the
/// message that survives, because without it `firebase_auth.unknown` answers
/// "sign-in failed" and nothing else.
String phoneAuthFailureReason(FirebaseAuthException e) {
  final tag = phoneAuthMessageTag(e.message);
  return tag == null
      ? 'firebase_auth.${e.code}'
      : 'firebase_auth.${e.code}.$tag';
}
