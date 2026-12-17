import 'dart:async';

import 'package:applovin_max_native/src/ad_classes.dart';
import 'package:applovin_max_native/src/ad_listeners.dart';
import 'package:applovin_max_native/src/enums.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

export 'package:applovin_max_native/src/ad_classes.dart';
export 'package:applovin_max_native/src/ad_listeners.dart';
export 'package:applovin_max_native/src/enums.dart';

const String _pluginVersion = '1.0.0';

/// Flutter entry point wrapping native AppLovin MAX SDKs directly via MethodChannel.
class AppLovinMAX {
  AppLovinMAX._();

  static const MethodChannel _methodChannel =
      MethodChannel('applovin_max_native');

  static Completer<MaxConfiguration?>? _initializeCompleter;
  static InterstitialListener? _interstitialListener;
  static RewardedAdListener? _rewardedAdListener;
  static bool _isHandlerRegistered = false;

  static void _ensureMethodCallHandler() {
    if (_isHandlerRegistered) return;
    _isHandlerRegistered = true;
    _methodChannel.setMethodCallHandler(_handleNativeMethodCall);
  }

  /// Initializes the AppLovin MAX SDK with [sdkKey].
  ///
  /// Concurrent calls while initialization is in-flight share the same Future.
  /// If initialization fails, subsequent calls retry cleanly.
  static Future<MaxConfiguration?> initialize(String sdkKey) async {
    final Completer<MaxConfiguration?>? active = _initializeCompleter;
    if (active != null) {
      return active.future;
    }

    final Completer<MaxConfiguration?> completer =
        Completer<MaxConfiguration?>();
    _initializeCompleter = completer;
    _ensureMethodCallHandler();

    try {
      final bool alreadyInitialized = await isInitialized() ?? false;
      if (alreadyInitialized) {
        final Map<dynamic, dynamic>? raw =
            await _methodChannel.invokeMethod<Map<dynamic, dynamic>>(
          'getConfiguration',
        );
        final MaxConfiguration config = MaxConfiguration.fromJson(
          raw == null ? const <String, dynamic>{} : Map<String, dynamic>.from(raw),
        );
        completer.complete(config);
        return await completer.future;
      }

      final Map<dynamic, dynamic>? raw =
          await _methodChannel.invokeMethod<Map<dynamic, dynamic>>(
        'initialize',
        <String, dynamic>{
          'plugin_version': _pluginVersion,
          'sdk_key': sdkKey,
        },
      );
      if (raw == null) {
        if (identical(_initializeCompleter, completer)) {
          _initializeCompleter = null;
        }
        completer.complete(null);
        return await completer.future;
      }

      final MaxConfiguration config =
          MaxConfiguration.fromJson(Map<String, dynamic>.from(raw));
      completer.complete(config);
      return await completer.future;
    } catch (e) {
      if (identical(_initializeCompleter, completer)) {
        _initializeCompleter = null;
      }
      if (!completer.isCompleted) {
        completer.complete(null);
      }
      debugPrint('Error initializing AppLovin MAX native plugin: $e');
      return null;
    }
  }

  /// Checks whether the underlying AppLovin MAX SDK is initialized.
  static Future<bool?> isInitialized() async {
    try {
      return await _methodChannel.invokeMethod<bool>('isInitialized');
    } catch (e) {
      debugPrint('Error checking AppLovin MAX initialization state: $e');
      return null;
    }
  }

  /// Launches the AppLovin MAX Mediation Debugger UI.
  static Future<void> showMediationDebugger() =>
      _invokeVoid('showMediationDebugger');

  //
  // PRIVACY & CMP APIs
  //

  static Future<void> setHasUserConsent(bool hasUserConsent) =>
      _invokeVoid('setHasUserConsent', <String, dynamic>{
        'value': hasUserConsent,
      });

  static Future<bool?> hasUserConsent() =>
      _methodChannel.invokeMethod<bool>('hasUserConsent');

  static Future<void> setDoNotSell(bool isDoNotSell) =>
      _invokeVoid('setDoNotSell', <String, dynamic>{'value': isDoNotSell});

  static Future<bool?> isDoNotSell() =>
      _methodChannel.invokeMethod<bool>('isDoNotSell');

  static Future<void> setTermsAndPrivacyPolicyFlowEnabled(bool enabled) =>
      _invokeVoid('setTermsAndPrivacyPolicyFlowEnabled', <String, dynamic>{
        'value': enabled,
      });

  static Future<void> setPrivacyPolicyUrl(String urlString) =>
      _invokeVoid('setPrivacyPolicyUrl', <String, dynamic>{
        'value': urlString,
      });

  static Future<void> setTermsOfServiceUrl(String urlString) =>
      _invokeVoid('setTermsOfServiceUrl', <String, dynamic>{
        'value': urlString,
      });

  static Future<void> setConsentFlowDebugUserGeography(
    ConsentFlowUserGeography userGeography,
  ) =>
      _invokeVoid('setConsentFlowDebugUserGeography', <String, dynamic>{
        'value': userGeography.value,
      });

  /// Shows the Google UMP / AppLovin CMP form to an existing user.
  ///
  /// Returns `null` on success, or a [MaxCMPError] on failure.
  static Future<MaxCMPError?> showCmpForExistingUser() async {
    final Map<dynamic, dynamic>? error =
        await _methodChannel.invokeMethod<Map<dynamic, dynamic>>(
      'showCmpForExistingUser',
    );
    if (error == null) return null;
    return MaxCMPError.fromJson(Map<String, dynamic>.from(error));
  }

  /// Returns whether a supported CMP SDK is integrated.
  static Future<bool?> hasSupportedCmp() =>
      _methodChannel.invokeMethod<bool>('hasSupportedCmp');

  //
  // GENERAL SDK SETTINGS
  //

  static Future<void> setUserId(String userId) =>
      _invokeVoid('setUserId', <String, dynamic>{'value': userId});

  static Future<void> setMuted(bool muted) =>
      _invokeVoid('setMuted', <String, dynamic>{'value': muted});

  static Future<void> setVerboseLogging(bool enabled) =>
      _invokeVoid('setVerboseLogging', <String, dynamic>{'value': enabled});

  static Future<void> setCreativeDebuggerEnabled(bool enabled) =>
      _invokeVoid('setCreativeDebuggerEnabled', <String, dynamic>{
        'value': enabled,
      });

  static Future<void> setTestDeviceAdvertisingIds(
    List<String> advertisingIdentifiers,
  ) =>
      _invokeVoid('setTestDeviceAdvertisingIds', <String, dynamic>{
        'value': advertisingIdentifiers,
      });

  static Future<void> setExtraParameter(String key, String? value) =>
      _invokeVoid('setExtraParameter', <String, dynamic>{
        'key': key,
        'value': value,
      });

  static Future<void> setInitializationAdUnitIds(List<String> adUnitIds) =>
      _invokeVoid('setInitializationAdUnitIds', <String, dynamic>{
        'value': adUnitIds,
      });

  //
  // INTERSTITIAL ADS
  //

  static void setInterstitialListener(InterstitialListener? listener) {
    _ensureMethodCallHandler();
    _interstitialListener = listener;
  }

  static Future<void> loadInterstitial(String adUnitId) =>
      _invokeVoid('loadInterstitial', <String, dynamic>{
        'ad_unit_id': adUnitId,
      });

  static Future<bool?> isInterstitialReady(String adUnitId) =>
      _methodChannel.invokeMethod<bool>('isInterstitialReady', <String, dynamic>{
        'ad_unit_id': adUnitId,
      });

  static Future<void> showInterstitial(
    String adUnitId, {
    String? placement,
    String? customData,
  }) =>
      _invokeVoid('showInterstitial', <String, dynamic>{
        'ad_unit_id': adUnitId,
        'placement': placement,
        'custom_data': customData,
      });

  static Future<void> setInterstitialExtraParameter(
    String adUnitId,
    String key,
    String? value,
  ) =>
      _invokeVoid('setInterstitialExtraParameter', <String, dynamic>{
        'ad_unit_id': adUnitId,
        'key': key,
        'value': value,
      });

  //
  // REWARDED ADS
  //

  static void setRewardedAdListener(RewardedAdListener? listener) {
    _ensureMethodCallHandler();
    _rewardedAdListener = listener;
  }

  static Future<void> loadRewardedAd(String adUnitId) =>
      _invokeVoid('loadRewardedAd', <String, dynamic>{
        'ad_unit_id': adUnitId,
      });

  static Future<bool?> isRewardedAdReady(String adUnitId) =>
      _methodChannel.invokeMethod<bool>('isRewardedAdReady', <String, dynamic>{
        'ad_unit_id': adUnitId,
      });

  static Future<void> showRewardedAd(
    String adUnitId, {
    String? placement,
    String? customData,
  }) =>
      _invokeVoid('showRewardedAd', <String, dynamic>{
        'ad_unit_id': adUnitId,
        'placement': placement,
        'custom_data': customData,
      });

  static Future<void> setRewardedAdExtraParameter(
    String adUnitId,
    String key,
    String? value,
  ) =>
      _invokeVoid('setRewardedAdExtraParameter', <String, dynamic>{
        'ad_unit_id': adUnitId,
        'key': key,
        'value': value,
      });

  //
  // INTERNAL HELPERS & NATIVE CALLBACK ROUTING
  //

  static Future<void> _invokeVoid(
    String method, [
    Map<String, dynamic>? arguments,
  ]) async {
    try {
      await _methodChannel.invokeMethod<void>(method, arguments);
    } catch (e) {
      debugPrint('Error calling $method on AppLovinMAX native bridge: $e');
    }
  }

  static Future<void> _handleNativeMethodCall(MethodCall call) async {
    try {
      final String method = call.method;
      final dynamic rawArgs = call.arguments;
      if (rawArgs is! Map) {
        throw ArgumentError('Arguments for $method must be a Map.');
      }
      final Map<String, dynamic> arguments = Map<String, dynamic>.from(rawArgs);

      switch (method) {
        // Interstitial events
        case 'OnInterstitialLoadedEvent':
          _interstitialListener?.onAdLoadedCallback(MaxAd.fromJson(arguments));
          return;
        case 'OnInterstitialLoadFailedEvent':
          _interstitialListener?.onAdLoadFailedCallback(
            arguments['adUnitId']?.toString() ?? '',
            MaxError.fromJson(arguments),
          );
          return;
        case 'OnInterstitialClickedEvent':
          _interstitialListener?.onAdClickedCallback(MaxAd.fromJson(arguments));
          return;
        case 'OnInterstitialDisplayedEvent':
          _interstitialListener?.onAdDisplayedCallback(
            MaxAd.fromJson(arguments),
          );
          return;
        case 'OnInterstitialAdFailedToDisplayEvent':
          final Map<String, dynamic> adMap = arguments['ad'] is Map
              ? Map<String, dynamic>.from(arguments['ad'] as Map)
              : const <String, dynamic>{};
          final Map<String, dynamic> errorMap = arguments['error'] is Map
              ? Map<String, dynamic>.from(arguments['error'] as Map)
              : const <String, dynamic>{};
          _interstitialListener?.onAdDisplayFailedCallback(
            MaxAd.fromJson(adMap),
            MaxError.fromJson(errorMap),
          );
          return;
        case 'OnInterstitialHiddenEvent':
          _interstitialListener?.onAdHiddenCallback(MaxAd.fromJson(arguments));
          return;
        case 'OnInterstitialAdRevenuePaid':
          _interstitialListener?.onAdRevenuePaidCallback?.call(
            MaxAd.fromJson(arguments),
          );
          return;

        // Rewarded events
        case 'OnRewardedAdLoadedEvent':
          _rewardedAdListener?.onAdLoadedCallback(MaxAd.fromJson(arguments));
          return;
        case 'OnRewardedAdLoadFailedEvent':
          _rewardedAdListener?.onAdLoadFailedCallback(
            arguments['adUnitId']?.toString() ?? '',
            MaxError.fromJson(arguments),
          );
          return;
        case 'OnRewardedAdClickedEvent':
          _rewardedAdListener?.onAdClickedCallback(MaxAd.fromJson(arguments));
          return;
        case 'OnRewardedAdDisplayedEvent':
          _rewardedAdListener?.onAdDisplayedCallback(MaxAd.fromJson(arguments));
          return;
        case 'OnRewardedAdFailedToDisplayEvent':
          final Map<String, dynamic> adMap = arguments['ad'] is Map
              ? Map<String, dynamic>.from(arguments['ad'] as Map)
              : const <String, dynamic>{};
          final Map<String, dynamic> errorMap = arguments['error'] is Map
              ? Map<String, dynamic>.from(arguments['error'] as Map)
              : const <String, dynamic>{};
          _rewardedAdListener?.onAdDisplayFailedCallback(
            MaxAd.fromJson(adMap),
            MaxError.fromJson(errorMap),
          );
          return;
        case 'OnRewardedAdHiddenEvent':
          _rewardedAdListener?.onAdHiddenCallback(MaxAd.fromJson(arguments));
          return;
        case 'OnRewardedAdReceivedRewardEvent':
          final int amount = arguments['rewardAmount'] is num
              ? (arguments['rewardAmount'] as num).toInt()
              : int.tryParse(arguments['rewardAmount']?.toString() ?? '0') ?? 0;
          final String label = arguments['rewardLabel']?.toString() ?? '';
          _rewardedAdListener?.onAdReceivedRewardCallback(
            MaxAd.fromJson(arguments),
            MaxReward(amount, label),
          );
          return;
        case 'OnRewardedAdRevenuePaid':
          _rewardedAdListener?.onAdRevenuePaidCallback?.call(
            MaxAd.fromJson(arguments),
          );
          return;
      }

      throw MissingPluginException('No handler for method $method');
    } catch (e) {
      debugPrint(
        'Error handling native callback ${call.method}: $e',
      );
    }
  }

  /// Resets static state between unit tests.
  @visibleForTesting
  static void resetForTesting() {
    _initializeCompleter = null;
    _interstitialListener = null;
    _rewardedAdListener = null;
    if (_isHandlerRegistered) {
      _methodChannel.setMethodCallHandler(null);
      _isHandlerRegistered = false;
    }
  }
}
