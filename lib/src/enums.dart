import 'package:flutter/foundation.dart';

/// User geography used to determine the consent flow shown by AppLovin MAX.
enum ConsentFlowUserGeography {
  /// User's geography is unknown.
  unknown('U'),

  /// Located in a GDPR-regulated region.
  gdpr('G'),

  /// Located in a non-GDPR region.
  other('O');

  final String value;
  const ConsentFlowUserGeography(this.value);

  static ConsentFlowUserGeography fromValue(String? raw) {
    return ConsentFlowUserGeography.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => ConsentFlowUserGeography.unknown,
    );
  }
}

/// App Tracking Transparency status (iOS only).
enum AppTrackingStatus {
  /// Unavailable (iOS < 14).
  unavailable('U'),

  /// User has not responded to the tracking prompt.
  notDetermined('N'),

  /// Tracking is restricted by system settings.
  restricted('R'),

  /// User denied tracking permission.
  denied('D'),

  /// User granted tracking permission.
  authorized('A');

  final String value;
  const AppTrackingStatus(this.value);

  static AppTrackingStatus fromValue(String? raw) {
    return AppTrackingStatus.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => AppTrackingStatus.unavailable,
    );
  }
}

/// Error codes for CMP flow.
enum CMPErrorCode {
  /// Unspecified error.
  unspecified(-1),

  /// CMP not integrated correctly.
  integrationError(1),

  /// CMP form is unavailable.
  formUnavailable(2),

  /// CMP form is not required.
  formNotRequired(3);

  final int value;
  const CMPErrorCode(this.value);

  static CMPErrorCode fromValue(int? raw) {
    return CMPErrorCode.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => CMPErrorCode.unspecified,
    );
  }
}

/// SDK error codes for load/display failures.
enum ErrorCode {
  /// Fallback error when no specific category applies.
  unspecified(-1),

  /// No eligible ads returned from mediated networks.
  noFill(204),

  /// Eligible ads found, but all failed to load.
  adLoadFailed(-5001),

  /// Error occurred while displaying the ad.
  adDisplayFailed(-4205),

  /// Network error during ad request.
  networkError(-1000),

  /// Network timeout during ad request.
  networkTimeout(-1001),

  /// Device is offline.
  noNetwork(-1009),

  /// Fullscreen ad is already showing.
  fullscreenAdAlreadyShowing(-23),

  /// Fullscreen ad was not loaded before showing.
  fullscreenAdNotReady(-24),

  /// Invalid view controller used for fullscreen ad (iOS only).
  fullscreenAdInvalidViewController(-25),

  /// "Don't Keep Activities" is enabled (Android only).
  dontKeepActivitiesEnabled(-5602),

  /// Invalid ad unit ID.
  invalidAdUnitId(-5603);

  final int value;
  const ErrorCode(this.value);

  /// Returns the matching [ErrorCode] for a given integer [value].
  static ErrorCode fromValue(int value) {
    for (final ErrorCode code in ErrorCode.values) {
      if (code.value == value) {
        return code;
      }
    }
    debugPrint('Unknown AppLovin MAX error code: $value');
    return ErrorCode.unspecified;
  }
}
