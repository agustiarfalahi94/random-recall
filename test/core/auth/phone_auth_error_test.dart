import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:random_recall/core/auth/phone_auth_error.dart';

/// A `FirebaseAuthException` shaped like the one Android throws. Constructing
/// it needs no Firebase app, which is why the classifier is a pure function.
FirebaseAuthException _error(String code, [String? message]) =>
    FirebaseAuthException(code: code, message: message);

void main() {
  group('classifyPhoneAuthError', () {
    test('wrong or expired code', () {
      for (final code in [
        'invalid-verification-code',
        'invalid-verification-id',
        'code-expired',
        'session-expired',
      ]) {
        expect(
          classifyPhoneAuthError(_error(code)),
          PhoneAuthFailure.invalidCode,
          reason: code,
        );
      }
    });

    test('too many requests from this device', () {
      expect(
        classifyPhoneAuthError(_error('too-many-requests')),
        PhoneAuthFailure.tooManyRequests,
      );
    });

    test('SMS quota used up', () {
      expect(
        classifyPhoneAuthError(_error('quota-exceeded')),
        PhoneAuthFailure.quotaExceeded,
      );
    });

    test('number already linked to another account', () {
      for (final code in [
        'credential-already-in-use',
        'provider-already-linked',
      ]) {
        expect(
          classifyPhoneAuthError(_error(code)),
          PhoneAuthFailure.credentialInUse,
          reason: code,
        );
      }
    });

    test('phone provider switched off in the project', () {
      for (final code in [
        'operation-not-allowed',
        'admin-restricted-operation',
      ]) {
        expect(
          classifyPhoneAuthError(_error(code)),
          PhoneAuthFailure.providerDisabled,
          reason: code,
        );
      }
    });

    test('app or device could not be verified', () {
      for (final code in [
        'app-not-authorized',
        'app-credential-mismatch',
        'missing-client-identifier',
        'invalid-app-credential',
        'captcha-check-failed',
      ]) {
        expect(
          classifyPhoneAuthError(_error(code)),
          PhoneAuthFailure.appNotVerified,
          reason: code,
        );
      }
    });

    test('number is not a valid one', () {
      expect(
        classifyPhoneAuthError(_error('invalid-phone-number')),
        PhoneAuthFailure.invalidNumber,
      );
    });

    test('network is down', () {
      expect(
        classifyPhoneAuthError(_error('network-request-failed')),
        PhoneAuthFailure.network,
      );
    });

    test('unmapped codes stay unknown instead of being guessed at', () {
      expect(
        classifyPhoneAuthError(_error('internal-error')),
        PhoneAuthFailure.unknown,
      );
      expect(
        classifyPhoneAuthError(_error('unknown')),
        PhoneAuthFailure.unknown,
      );
    });
  });

  group('phoneAuthMessageTag', () {
    test('pulls the operator reason out of the brackets Android uses', () {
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

    test('recognises the bare numeric error code', () {
      expect(
        phoneAuthMessageTag(
          'An internal error has occurred. [ Error code:39 ]',
        ),
        'ERROR_39',
      );
    });

    test('returns null when there is nothing to lift out', () {
      expect(phoneAuthMessageTag(null), isNull);
      expect(phoneAuthMessageTag(''), isNull);
      expect(
        phoneAuthMessageTag('The supplied auth credential is malformed'),
        isNull,
      );
    });

    test('never returns a phone number or free text as a tag', () {
      // Regression guard: the reason label outlives the device, so the number
      // must not be able to travel with it.
      expect(phoneAuthMessageTag('SMS failed for +60146281180'), isNull);
      expect(phoneAuthMessageTag('failed for 146281180'), isNull);
    });
  });

  group('phoneAuthFailureReason', () {
    test('is the code alone when the message carries no tag', () {
      expect(
        phoneAuthFailureReason(_error('invalid-phone-number')),
        'firebase_auth.invalid-phone-number',
      );
    });

    test('carries the hidden reason so the billing case is visible', () {
      expect(
        phoneAuthFailureReason(
          _error(
            'unknown',
            'An internal error has occurred. [ BILLING_NOT_ENABLED ]',
          ),
        ),
        'firebase_auth.unknown.BILLING_NOT_ENABLED',
      );
    });

    test('contains no part of the phone number', () {
      final reason = phoneAuthFailureReason(
        _error(
          'unknown',
          'Verification for +60146281180 failed [ QUOTA_EXCEEDED ]',
        ),
      );
      expect(reason, 'firebase_auth.unknown.QUOTA_EXCEEDED');
      expect(reason.contains('146281180'), isFalse);
    });
  });
}
