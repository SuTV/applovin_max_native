import 'package:applovin_max_native/src/enums.dart';

/// Represents an ad served by AppLovin MAX.
class MaxAd {
  final String adUnitId;
  final String adFormat;
  final String networkName;
  final String networkPlacement;
  final double revenue;
  final String revenuePrecision;
  final String creativeId;
  final String dspName;
  final String placement;
  final int latencyMillis;

  const MaxAd({
    required this.adUnitId,
    required this.adFormat,
    required this.networkName,
    required this.networkPlacement,
    required this.revenue,
    required this.revenuePrecision,
    required this.creativeId,
    required this.dspName,
    required this.placement,
    required this.latencyMillis,
  });

  factory MaxAd.fromJson(Map<String, dynamic> json) {
    return MaxAd(
      adUnitId: json['adUnitId']?.toString() ?? '',
      adFormat: json['adFormat']?.toString() ?? '',
      networkName: json['networkName']?.toString() ?? '',
      networkPlacement: json['networkPlacement']?.toString() ?? '',
      revenue: double.tryParse(json['revenue']?.toString() ?? '0') ?? 0.0,
      revenuePrecision: json['revenuePrecision']?.toString() ?? '',
      creativeId: json['creativeId']?.toString() ?? '',
      dspName: json['dspName']?.toString() ?? '',
      placement: json['placement']?.toString() ?? '',
      latencyMillis: int.tryParse(json['latencyMillis']?.toString() ?? '0') ?? 0,
    );
  }

  @override
  String toString() {
    return '{MaxAd: {adUnitId: $adUnitId, adFormat: $adFormat, '
        'networkName: $networkName, networkPlacement: $networkPlacement, '
        'revenue: $revenue, revenuePrecision: $revenuePrecision, '
        'creativeId: $creativeId, dspName: $dspName, placement: $placement, '
        'latencyMillis: $latencyMillis}}';
  }
}

/// Represents a reward granted to the user by a rewarded ad.
class MaxReward {
  final int amount;
  final String label;

  const MaxReward(this.amount, this.label);

  @override
  String toString() => '{MaxReward: {amount: $amount, label: $label}}';
}

/// Encapsulates details about a MAX load or display failure.
class MaxError {
  final ErrorCode code;
  final String message;
  final int mediatedNetworkErrorCode;
  final String mediatedNetworkErrorMessage;

  const MaxError(
    this.code,
    this.message, {
    this.mediatedNetworkErrorCode = 0,
    this.mediatedNetworkErrorMessage = '',
  });

  factory MaxError.fromJson(Map<String, dynamic> json) {
    final rawCode = json['code'];
    final int codeValue = rawCode is num
        ? rawCode.toInt()
        : int.tryParse(rawCode?.toString() ?? '') ?? -1;
    final rawNetCode = json['mediatedNetworkErrorCode'];
    final int netCodeValue = rawNetCode is num
        ? rawNetCode.toInt()
        : int.tryParse(rawNetCode?.toString() ?? '') ?? 0;

    return MaxError(
      ErrorCode.fromValue(codeValue),
      json['message']?.toString() ?? '',
      mediatedNetworkErrorCode: netCodeValue,
      mediatedNetworkErrorMessage:
          json['mediatedNetworkErrorMessage']?.toString() ?? '',
    );
  }

  @override
  String toString() {
    return '{MaxError: {code: $code, message: $message}}';
  }
}

/// Encapsulates AppLovin SDK configuration flags returned upon initialization.
class MaxConfiguration {
  final String? countryCode;
  final bool? isTestModeEnabled;
  final ConsentFlowUserGeography? consentFlowUserGeography;
  final AppTrackingStatus? appTrackingStatus;

  const MaxConfiguration(
    this.countryCode,
    this.isTestModeEnabled,
    this.consentFlowUserGeography,
    this.appTrackingStatus,
  );

  factory MaxConfiguration.fromJson(Map<String, dynamic> json) {
    final rawGeo = json['consentFlowUserGeography']?.toString();
    final ConsentFlowUserGeography? geography =
        rawGeo == null ? null : ConsentFlowUserGeography.fromValue(rawGeo);

    final rawAtt = json['appTrackingStatus']?.toString();
    final AppTrackingStatus? trackingStatus =
        rawAtt == null ? null : AppTrackingStatus.fromValue(rawAtt);

    return MaxConfiguration(
      json['countryCode']?.toString(),
      json['isTestModeEnabled'] as bool?,
      geography,
      trackingStatus,
    );
  }

  @override
  String toString() {
    return '{MaxConfiguration: {countryCode: $countryCode, '
        'isTestModeEnabled: $isTestModeEnabled, '
        'consentFlowUserGeography: $consentFlowUserGeography, '
        'appTrackingStatus: $appTrackingStatus}}';
  }
}

/// Represents an error returned by the CMP flow.
class MaxCMPError {
  final CMPErrorCode code;
  final String message;
  final int cmpCode;
  final String cmpMessage;

  const MaxCMPError(this.code, this.message, this.cmpCode, this.cmpMessage);

  factory MaxCMPError.fromJson(Map<String, dynamic> json) {
    final rawCode = json['code'];
    final int codeValue = rawCode is num
        ? rawCode.toInt()
        : int.tryParse(rawCode?.toString() ?? '') ?? -1;
    final rawCmpCode = json['cmpCode'];
    final int cmpCodeValue = rawCmpCode is num
        ? rawCmpCode.toInt()
        : int.tryParse(rawCmpCode?.toString() ?? '') ?? -1;

    return MaxCMPError(
      CMPErrorCode.fromValue(codeValue),
      json['message']?.toString() ?? '',
      cmpCodeValue,
      json['cmpMessage']?.toString() ?? '',
    );
  }

  @override
  String toString() {
    return '{MaxCMPError: {code: $code, message: $message, '
        'cmpCode: $cmpCode, cmpMessage: $cmpMessage}}';
  }
}
