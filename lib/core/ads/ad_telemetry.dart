/// Vocabulary for the ad funnel event (`ad_funnel`), kept pure so the stage
/// names and the failure labels can be asserted without the ads SDK.
///
/// The funnel is deliberately one event with a `stage` parameter instead of four
/// event names: Analytics reports on `ad_funnel` filtered by stage, and a new
/// stage never needs a new event registration in the console.
///
/// `requested` → `filled` → `shown` is the healthy path. `failed` and `blocked`
/// are the two ways it stops short, and they are different problems:
///  * `blocked` — we never asked (no consent, no ad unit configured);
///  * `failed` — we asked and the SDK or the network said no, with `reason`.
library;

/// Stages, in the order the funnel is read.
const String adStageRequested = 'requested';
const String adStageFilled = 'filled';
const String adStageShown = 'shown';
const String adStageFailed = 'failed';
const String adStageBlocked = 'blocked';

const String adPlacementBanner = 'banner';
const String adPlacementInterstitial = 'interstitial';

/// Maps a Google Mobile Ads error code to a stable, low-cardinality label.
///
/// Raw codes are fine as numbers but unreadable in a report, and the error
/// *message* is unusable (high cardinality, often contains a request id). These
/// five labels are everything a decision needs: no fill means inventory, network
/// means the device, internal means the SDK, invalid request means our config.
String adFailureReason(int? code) {
  return switch (code) {
    0 => 'internal',
    1 => 'invalid_request',
    2 => 'network',
    3 => 'no_fill',
    _ => 'other',
  };
}
