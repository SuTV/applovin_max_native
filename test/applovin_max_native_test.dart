import 'package:applovin_max_native/applovin_max_native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('applovin_max_native');
  final List<MethodCall> recordedCalls = <MethodCall>[];

  setUp(() {
    recordedCalls.clear();
    AppLovinMAX.resetForTesting();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      recordedCalls.add(call);
      switch (call.method) {
        case 'isInitialized':
          return false;
        case 'initialize':
          return <String, dynamic>{
            'countryCode': 'US',
            'isTestModeEnabled': true,
            'consentFlowUserGeography': 'O',
            'appTrackingStatus': 'A',
          };
        case 'hasSupportedCmp':
          return true;
        case 'showCmpForExistingUser':
          return null;
        case 'isInterstitialReady':
          return true;
        case 'isRewardedAdReady':
          return true;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    AppLovinMAX.resetForTesting();
  });

  group('AppLovinMAX initialization & settings', () {
    test('initialize sends sdk_key, parses configuration, and coalesces concurrent calls', () async {
      int initInvokeCount = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        recordedCalls.add(call);
        if (call.method == 'isInitialized') return false;
        if (call.method == 'initialize') {
          initInvokeCount += 1;
          await Future<void>.delayed(const Duration(milliseconds: 10));
          return <String, dynamic>{
            'countryCode': 'DE',
            'isTestModeEnabled': false,
            'consentFlowUserGeography': 'G',
            'appTrackingStatus': 'D',
          };
        }
        return null;
      });

      final results = await Future.wait<MaxConfiguration?>(<Future<MaxConfiguration?>>[
        AppLovinMAX.initialize('sdk-key-123'),
        AppLovinMAX.initialize('sdk-key-123'),
      ]);

      expect(initInvokeCount, 1);
      expect(results[0]?.countryCode, 'DE');
      expect(results[0]?.isTestModeEnabled, isFalse);
      expect(results[0]?.consentFlowUserGeography, ConsentFlowUserGeography.gdpr);
      expect(results[0]?.appTrackingStatus, AppTrackingStatus.denied);
      expect(results[1]?.consentFlowUserGeography, ConsentFlowUserGeography.gdpr);
    });

    test('initialize retries cleanly after a failed initialization attempt', () async {
      int attempt = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        if (call.method == 'isInitialized') return false;
        if (call.method == 'initialize') {
          attempt += 1;
          if (attempt == 1) {
            throw PlatformException(code: 'INIT_FAILED', message: 'transient');
          }
          return <String, dynamic>{
            'countryCode': 'VN',
            'isTestModeEnabled': true,
            'consentFlowUserGeography': 'O',
          };
        }
        return null;
      });

      final first = await AppLovinMAX.initialize('sdk-key-retry');
      expect(first, isNull);

      final second = await AppLovinMAX.initialize('sdk-key-retry');
      expect(second, isNotNull);
      expect(second!.countryCode, 'VN');
      expect(attempt, 2);
    });

    test('hot restart queries getConfiguration when native SDK is already initialized', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        recordedCalls.add(call);
        if (call.method == 'isInitialized') return true;
        if (call.method == 'getConfiguration') {
          return <String, dynamic>{
            'countryCode': 'JP',
            'isTestModeEnabled': false,
            'consentFlowUserGeography': 'O',
          };
        }
        return null;
      });

      final config = await AppLovinMAX.initialize('sdk-key-hot');
      expect(config?.countryCode, 'JP');
      expect(
        recordedCalls.map((c) => c.method).toList(),
        <String>['isInitialized', 'getConfiguration'],
      );
    });

    test('forwards privacy/CMP settings and parses MaxCMPError', () async {
      await AppLovinMAX.setTermsAndPrivacyPolicyFlowEnabled(false);
      await AppLovinMAX.setTestDeviceAdvertisingIds(<String>['idfa-1', 'gaid-2']);
      await AppLovinMAX.setUserId('user_42');

      expect(await AppLovinMAX.hasSupportedCmp(), isTrue);
      expect(await AppLovinMAX.showCmpForExistingUser(), isNull);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        if (call.method == 'showCmpForExistingUser') {
          return <String, dynamic>{
            'code': 2,
            'message': 'Form unavailable',
            'cmpCode': 404,
            'cmpMessage': 'Not found',
          };
        }
        return null;
      });

      final MaxCMPError? cmpError = await AppLovinMAX.showCmpForExistingUser();
      expect(cmpError, isNotNull);
      expect(cmpError!.code, CMPErrorCode.formUnavailable);
      expect(cmpError.message, 'Form unavailable');
      expect(cmpError.cmpCode, 404);
      expect(cmpError.cmpMessage, 'Not found');
    });
  });

  group('Interstitial & Rewarded callback dispatch', () {
    Future<void> simulateNativeEvent(
      String method,
      Map<String, dynamic> payload,
    ) async {
      final ByteData encoded =
          const StandardMethodCodec().encodeMethodCall(MethodCall(method, payload));
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        channel.name,
        encoded,
        (_) {},
      );
    }

    test('dispatches all interstitial listener callbacks accurately', () async {
      final List<String> events = <String>[];
      MaxError? capturedLoadError;
      MaxError? capturedDisplayError;
      MaxAd? capturedRevenueAd;

      AppLovinMAX.setInterstitialListener(
        InterstitialListener(
          onAdLoadedCallback: (ad) => events.add('loaded:${ad.adUnitId}'),
          onAdLoadFailedCallback: (adUnitId, error) {
            events.add('load_failed:$adUnitId');
            capturedLoadError = error;
          },
          onAdDisplayedCallback: (ad) => events.add('displayed:${ad.adUnitId}'),
          onAdDisplayFailedCallback: (ad, error) {
            events.add('display_failed:${ad.adUnitId}');
            capturedDisplayError = error;
          },
          onAdClickedCallback: (ad) => events.add('clicked:${ad.adUnitId}'),
          onAdHiddenCallback: (ad) => events.add('hidden:${ad.adUnitId}'),
          onAdRevenuePaidCallback: (ad) {
            events.add('revenue:${ad.revenue}');
            capturedRevenueAd = ad;
          },
        ),
      );

      final Map<String, dynamic> adPayload = <String, dynamic>{
        'adUnitId': 'inter_unit_1',
        'adFormat': 'INTER',
        'networkName': 'AppLovin',
        'networkPlacement': 'default',
        'revenue': 0.0125,
        'revenuePrecision': 'exact',
        'creativeId': 'cr_1',
        'dspName': '',
        'placement': 'export',
        'latencyMillis': 420,
      };

      await simulateNativeEvent('OnInterstitialLoadedEvent', adPayload);
      await simulateNativeEvent('OnInterstitialLoadFailedEvent', <String, dynamic>{
        'adUnitId': 'inter_unit_1',
        'code': 204,
        'message': 'No fill',
      });
      await simulateNativeEvent('OnInterstitialDisplayedEvent', adPayload);
      await simulateNativeEvent('OnInterstitialAdFailedToDisplayEvent', <String, dynamic>{
        'ad': adPayload,
        'error': <String, dynamic>{
          'adUnitId': 'inter_unit_1',
          'code': -4205,
          'message': 'Display failed',
        },
      });
      await simulateNativeEvent('OnInterstitialClickedEvent', adPayload);
      await simulateNativeEvent('OnInterstitialAdRevenuePaid', adPayload);
      await simulateNativeEvent('OnInterstitialHiddenEvent', adPayload);

      expect(events, <String>[
        'loaded:inter_unit_1',
        'load_failed:inter_unit_1',
        'displayed:inter_unit_1',
        'display_failed:inter_unit_1',
        'clicked:inter_unit_1',
        'revenue:0.0125',
        'hidden:inter_unit_1',
      ]);
      expect(capturedLoadError?.code, ErrorCode.noFill);
      expect(capturedDisplayError?.code, ErrorCode.adDisplayFailed);
      expect(capturedRevenueAd?.networkName, 'AppLovin');
      expect(capturedRevenueAd?.latencyMillis, 420);
    });

    test('dispatches all rewarded listener callbacks including reward event', () async {
      final List<String> events = <String>[];
      MaxReward? capturedReward;

      AppLovinMAX.setRewardedAdListener(
        RewardedAdListener(
          onAdLoadedCallback: (ad) => events.add('loaded:${ad.adUnitId}'),
          onAdLoadFailedCallback: (adUnitId, error) =>
              events.add('load_failed:$adUnitId:${error.code.value}'),
          onAdDisplayedCallback: (ad) => events.add('displayed'),
          onAdDisplayFailedCallback: (ad, error) =>
              events.add('display_failed:${error.code.value}'),
          onAdClickedCallback: (ad) => events.add('clicked'),
          onAdHiddenCallback: (ad) => events.add('hidden'),
          onAdReceivedRewardCallback: (ad, reward) {
            events.add('reward:${reward.amount}:${reward.label}');
            capturedReward = reward;
          },
          onAdRevenuePaidCallback: (ad) => events.add('revenue:${ad.revenue}'),
        ),
      );

      final Map<String, dynamic> adPayload = <String, dynamic>{
        'adUnitId': 'rew_unit_1',
        'adFormat': 'REWARDED',
        'networkName': 'AppLovin',
        'networkPlacement': 'rew_place',
        'revenue': 0.05,
        'revenuePrecision': 'estimated',
        'creativeId': 'cr_rew',
        'dspName': '',
        'placement': 'bonus',
        'latencyMillis': 650,
      };

      await simulateNativeEvent('OnRewardedAdLoadedEvent', adPayload);
      await simulateNativeEvent('OnRewardedAdLoadFailedEvent', <String, dynamic>{
        'adUnitId': 'rew_unit_1',
        'code': -1009,
        'message': 'Offline',
      });
      await simulateNativeEvent('OnRewardedAdDisplayedEvent', adPayload);
      await simulateNativeEvent('OnRewardedAdFailedToDisplayEvent', <String, dynamic>{
        'ad': adPayload,
        'error': <String, dynamic>{
          'adUnitId': 'rew_unit_1',
          'code': -24,
          'message': 'Not ready',
        },
      });
      await simulateNativeEvent('OnRewardedAdClickedEvent', adPayload);
      await simulateNativeEvent('OnRewardedAdReceivedRewardEvent', <String, dynamic>{
        ...adPayload,
        'rewardAmount': 10,
        'rewardLabel': 'coins',
      });
      await simulateNativeEvent('OnRewardedAdRevenuePaid', adPayload);
      await simulateNativeEvent('OnRewardedAdHiddenEvent', adPayload);

      expect(events, <String>[
        'loaded:rew_unit_1',
        'load_failed:rew_unit_1:-1009',
        'displayed',
        'display_failed:-24',
        'clicked',
        'reward:10:coins',
        'revenue:0.05',
        'hidden',
      ]);
      expect(capturedReward?.amount, 10);
      expect(capturedReward?.label, 'coins');
    });
  });
}
