import 'package:flutter_test/flutter_test.dart';
import 'package:random_recall/core/ads/ad_telemetry.dart';

// The ad funnel is only useful if its labels stay readable and bounded. These
// tests pin the five labels and, more importantly, that an unknown code cannot
// leak a raw number into the parameter (which would turn one row into hundreds).

void main() {
  group('adFailureReason', () {
    test('maps the four Google Mobile Ads codes to readable labels', () {
      expect(adFailureReason(0), 'internal');
      expect(adFailureReason(1), 'invalid_request');
      expect(adFailureReason(2), 'network');
      expect(adFailureReason(3), 'no_fill');
    });

    test('an unknown or missing code collapses to other', () {
      expect(adFailureReason(99), 'other');
      expect(adFailureReason(-1), 'other');
      expect(adFailureReason(null), 'other');
    });

    test('every label is lowercase and contains no digits', () {
      for (final code in [null, -5, 0, 1, 2, 3, 7, 12345]) {
        final label = adFailureReason(code);
        expect(label, label.toLowerCase());
        expect(
          label.contains(RegExp(r'\d')),
          isFalse,
          reason:
              'label "$label" carries a number — the parameter is unbounded',
        );
      }
    });
  });

  test('stage and placement names are the documented ones', () {
    expect(adStageRequested, 'requested');
    expect(adStageFilled, 'filled');
    expect(adStageShown, 'shown');
    expect(adStageFailed, 'failed');
    expect(adStageBlocked, 'blocked');
    expect(adPlacementBanner, 'banner');
    expect(adPlacementInterstitial, 'interstitial');
  });
}
