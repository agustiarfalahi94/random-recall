import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:random_recall/core/auth/phone_auth_error.dart';

/// A `FirebaseAuthException` shaped like the one Android throws. Constructing
/// it needs no Firebase app, which is why the classifier is a pure function.
FirebaseAuthException _error(String code, [String? message]) =>
    FirebaseAuthException(code: code, message: message);

void main() {
  // One table instead of a test per group: the mapping is a lookup, and a
  // failing row prints the code that broke it.
  final expected = <String, PhoneAuthFailure>{
    'invalid-verification-code': PhoneAuthFailure.invalidCode,
    'invalid-verification-id': PhoneAuthFailure.invalidCode,
    'code-expired': PhoneAuthFailure.invalidCode,
    'session-expired': PhoneAuthFailure.invalidCode,
    'too-many-requests': PhoneAuthFailure.tooManyRequests,
    'quota-exceeded': PhoneAuthFailure.quotaExceeded,
    'credential-already-in-use': PhoneAuthFailure.credentialInUse,
    'provider-already-linked': PhoneAuthFailure.credentialInUse,
    'operation-not-allowed': PhoneAuthFailure.providerDisabled,
    'admin-restricted-operation': PhoneAuthFailure.providerDisabled,
    'app-not-authorized': PhoneAuthFailure.appNotVerified,
    'missing-client-identifier': PhoneAuthFailure.appNotVerified,
    'invalid-app-credential': PhoneAuthFailure.appNotVerified,
    'invalid-phone-number': PhoneAuthFailure.invalidNumber,
    'network-request-failed': PhoneAuthFailure.network,
  };

  test('every known code maps to the sentence it deserves', () {
    expected.forEach((code, failure) {
      expect(classifyPhoneAuthError(_error(code)), failure, reason: code);
    });
  });

  test('an unmapped code stays unknown instead of being guessed at', () {
    for (final code in [
      'internal-error',
      'unknown',
      'app-credential-mismatch',
    ]) {
      expect(
        classifyPhoneAuthError(_error(code)),
        PhoneAuthFailure.unknown,
        reason: code,
      );
    }
  });

  test('the bracket tag is lifted out of the message', () {
    expect(
      phoneAuthMessageTag(
        'An internal error has occurred. [ BILLING_NOT_ENABLED ]',
      ),
      'BILLING_NOT_ENABLED',
    );
    expect(
      phoneAuthMessageTag('SMS verification failed [ INVALID_PHONE_NUMBER ]'),
      'INVALID_PHONE_NUMBER',
    );
  });

  test('nothing is lifted out of a message that has no tag', () {
    expect(phoneAuthMessageTag(null), isNull);
    expect(phoneAuthMessageTag(''), isNull);
    expect(
      phoneAuthMessageTag('The supplied auth credential is malformed'),
      isNull,
    );
  });

  test('never returns a phone number or free text as a tag', () {
    // The reason label outlives the device, so the number must not travel with
    // it. A bare number, or an unbracketed run of digits, is not a tag.
    expect(phoneAuthMessageTag('SMS failed for +60146281180'), isNull);
    expect(phoneAuthMessageTag('failed for 146281180'), isNull);
    expect(phoneAuthMessageTag('[60146281180]'), isNull);
  });

  test('the reason is the code alone, or the code plus the hidden tag', () {
    expect(
      phoneAuthFailureReason(_error('invalid-phone-number')),
      'firebase_auth.invalid-phone-number',
    );
    final billing = phoneAuthFailureReason(
      _error(
        'unknown',
        'Verification for +60146281180 failed '
            '[ BILLING_NOT_ENABLED ]',
      ),
    );
    expect(billing, 'firebase_auth.unknown.BILLING_NOT_ENABLED');
    expect(billing.contains('146281180'), isFalse);
  });
}
