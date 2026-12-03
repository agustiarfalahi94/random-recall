// Pins the labels that Analytics and Crashlytics group sign-in failures by.
// Firebase cannot be instantiated in unit tests, so only the pure statics are
// exercised here (same approach as is_verified_user_test.dart).
//
// The labels matter more than they look: a signing-key rotation arrives as
// `canceled`, so `google_sign_in.canceled` is the row that has to stay stable
// for the chart to show it (docs/SESSION_NOTES.md §18).
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:random_recall/core/auth/auth_service.dart';

void main() {
  group('AuthService.isGoogleUserCancellation', () {
    test('a back-press, an interruption and missing UI are cancellations', () {
      for (final code in [
        GoogleSignInExceptionCode.canceled,
        GoogleSignInExceptionCode.interrupted,
        GoogleSignInExceptionCode.uiUnavailable,
      ]) {
        expect(
          AuthService.isGoogleUserCancellation(code),
          isTrue,
          reason: '${code.name} must not be reported as a failure',
        );
      }
    });

    test('configuration and unknown errors are failures', () {
      for (final code in [
        GoogleSignInExceptionCode.unknownError,
        GoogleSignInExceptionCode.clientConfigurationError,
        GoogleSignInExceptionCode.providerConfigurationError,
        GoogleSignInExceptionCode.userMismatch,
      ]) {
        expect(
          AuthService.isGoogleUserCancellation(code),
          isFalse,
          reason: '${code.name} must reach Crashlytics',
        );
      }
    });
  });

  group('AuthService.signInFailureReason', () {
    test('a google_sign_in code becomes google_sign_in.<code>', () {
      expect(
        AuthService.signInFailureReason(
          const GoogleSignInException(
            code: GoogleSignInExceptionCode.userMismatch,
          ),
        ),
        'google_sign_in.userMismatch',
      );
    });

    test('anything else falls back to its type, never its message', () {
      expect(
        AuthService.signInFailureReason(
          StateError('Google Sign-In returned no ID token'),
        ),
        'unexpected.StateError',
      );
    });
  });
}
