import 'package:applovin_max_native/src/ad_classes.dart';

/// Base listener interface for general MAX ad events.
abstract class AdListener {
  final Function(MaxAd ad) onAdLoadedCallback;
  final Function(String adUnitId, MaxError error) onAdLoadFailedCallback;
  final Function(MaxAd ad) onAdClickedCallback;
  final Function(MaxAd ad)? onAdRevenuePaidCallback;

  const AdListener({
    required this.onAdLoadedCallback,
    required this.onAdLoadFailedCallback,
    required this.onAdClickedCallback,
    this.onAdRevenuePaidCallback,
  });
}

/// Listener for fullscreen ad events (Interstitial / Rewarded).
abstract class FullscreenAdListener extends AdListener {
  final Function(MaxAd ad) onAdDisplayedCallback;
  final Function(MaxAd ad, MaxError error) onAdDisplayFailedCallback;
  final Function(MaxAd ad) onAdHiddenCallback;

  const FullscreenAdListener({
    required super.onAdLoadedCallback,
    required super.onAdLoadFailedCallback,
    required super.onAdClickedCallback,
    super.onAdRevenuePaidCallback,
    required this.onAdDisplayedCallback,
    required this.onAdDisplayFailedCallback,
    required this.onAdHiddenCallback,
  });
}

/// Listener for interstitial ad events.
class InterstitialListener extends FullscreenAdListener {
  const InterstitialListener({
    required super.onAdLoadedCallback,
    required super.onAdLoadFailedCallback,
    required super.onAdDisplayedCallback,
    required super.onAdDisplayFailedCallback,
    required super.onAdClickedCallback,
    required super.onAdHiddenCallback,
    super.onAdRevenuePaidCallback,
  });
}

/// Listener for rewarded ad events.
class RewardedAdListener extends FullscreenAdListener {
  final Function(MaxAd ad, MaxReward reward) onAdReceivedRewardCallback;

  const RewardedAdListener({
    required super.onAdLoadedCallback,
    required super.onAdLoadFailedCallback,
    required super.onAdDisplayedCallback,
    required super.onAdDisplayFailedCallback,
    required super.onAdClickedCallback,
    required super.onAdHiddenCallback,
    super.onAdRevenuePaidCallback,
    required this.onAdReceivedRewardCallback,
  });
}
