import Flutter
import UIKit
import AppLovinSDK

/// Dedicated proxy for `MAAdRevenueDelegate` so revenue callbacks do not overlap
/// with the deprecated `MAAdDelegate.didPayRevenue(for:)` optional method.
private final class RevenueDelegateProxy: NSObject, MAAdRevenueDelegate {
    private let onRevenuePaid: (MAAd) -> Void

    init(onRevenuePaid: @escaping (MAAd) -> Void) {
        self.onRevenuePaid = onRevenuePaid
        super.init()
    }

    func didPayRevenue(for ad: MAAd) {
        onRevenuePaid(ad)
    }
}

@objc(ApplovinMaxNativePlugin)
public final class ApplovinMaxNativePlugin: NSObject, FlutterPlugin, MAAdDelegate, MARewardedAdDelegate {
    private static let channelName = "applovin_max_native"

    private let channel: FlutterMethodChannel
    private var isInitializing = false
    private var pendingInitResults: [FlutterResult] = []
    private var cachedConfiguration: ALSdkConfiguration?

    private var pendingTestDeviceIds: [String]?
    private var pendingInitAdUnitIds: [String]?

    private var interstitials: [String: MAInterstitialAd] = [:]
    private var rewardedAds: [String: MARewardedAd] = [:]

    private lazy var revenueProxy = RevenueDelegateProxy { [weak self] ad in
        self?.handleRevenuePaid(ad)
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: channelName,
            binaryMessenger: registrar.messenger()
        )
        let instance = ApplovinMaxNativePlugin(channel: channel)
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    private init(channel: FlutterMethodChannel) {
        self.channel = channel
        super.init()
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any]

        switch call.method {
        case "initialize":
            let pluginVersion = (args?["plugin_version"] as? String) ?? "1.0.0"
            let sdkKey = (args?["sdk_key"] as? String) ?? ""
            handleInitialize(pluginVersion: pluginVersion, sdkKey: sdkKey, result: result)

        case "isInitialized":
            result(ALSdk.shared().isInitialized)

        case "getConfiguration":
            result(configurationDict(cachedConfiguration ?? ALSdk.shared().configuration))

        case "showMediationDebugger":
            DispatchQueue.main.async {
                ALSdk.shared().showMediationDebugger()
                result(nil)
            }

        case "setHasUserConsent":
            let value = (args?["value"] as? Bool) ?? false
            ALPrivacySettings.setHasUserConsent(value)
            result(nil)

        case "hasUserConsent":
            result(ALPrivacySettings.hasUserConsent())

        case "setDoNotSell":
            let value = (args?["value"] as? Bool) ?? false
            ALPrivacySettings.setDoNotSell(value)
            result(nil)

        case "isDoNotSell":
            result(ALPrivacySettings.isDoNotSell())

        case "setUserId":
            ALSdk.shared().settings.userIdentifier = args?["value"] as? String
            result(nil)

        case "setMuted":
            let value = (args?["value"] as? Bool) ?? false
            ALSdk.shared().settings.isMuted = value
            result(nil)

        case "setVerboseLogging":
            let value = (args?["value"] as? Bool) ?? false
            ALSdk.shared().settings.isVerboseLoggingEnabled = value
            result(nil)

        case "setCreativeDebuggerEnabled":
            let value = (args?["value"] as? Bool) ?? true
            ALSdk.shared().settings.isCreativeDebuggerEnabled = value
            result(nil)

        case "setTestDeviceAdvertisingIds":
            pendingTestDeviceIds = args?["value"] as? [String]
            result(nil)

        case "setInitializationAdUnitIds":
            pendingInitAdUnitIds = args?["value"] as? [String]
            result(nil)

        case "setExtraParameter":
            guard let key = args?["key"] as? String, !key.isEmpty else {
                result(FlutterError(code: "INVALID_ARGS", message: "Extra parameter key cannot be empty", details: nil))
                return
            }
            let value = args?["value"] as? String
            ALSdk.shared().settings.setExtraParameterForKey(key, value: value)
            result(nil)

        case "setTermsAndPrivacyPolicyFlowEnabled":
            let value = (args?["value"] as? Bool) ?? false
            ALSdk.shared().settings.termsAndPrivacyPolicyFlowSettings.isEnabled = value
            result(nil)

        case "setPrivacyPolicyUrl":
            if let raw = args?["value"] as? String, let url = URL(string: raw) {
                ALSdk.shared().settings.termsAndPrivacyPolicyFlowSettings.privacyPolicyURL = url
            }
            result(nil)

        case "setTermsOfServiceUrl":
            if let raw = args?["value"] as? String, let url = URL(string: raw) {
                ALSdk.shared().settings.termsAndPrivacyPolicyFlowSettings.termsOfServiceURL = url
            }
            result(nil)

        case "setConsentFlowDebugUserGeography":
            let raw = (args?["value"] as? String) ?? "U"
            ALSdk.shared().settings.termsAndPrivacyPolicyFlowSettings.debugUserGeography =
                parseUserGeography(raw)
            result(nil)

        case "hasSupportedCmp":
            if !ALSdk.shared().isInitialized && !isInitializing {
                result(false)
                return
            }
            result(ALSdk.shared().cmpService.hasSupportedCMP())

        case "showCmpForExistingUser":
            if !ALSdk.shared().isInitialized && !isInitializing {
                result([
                    "code": ALCMPErrorCode.integrationError.rawValue,
                    "message": "AppLovin SDK is not initialized.",
                    "cmpCode": -1,
                    "cmpMessage": ""
                ])
                return
            }
            DispatchQueue.main.async {
                ALSdk.shared().cmpService.showCMPForExistingUser { error in
                    DispatchQueue.main.async {
                        if let error = error {
                            result([
                                "code": error.code.rawValue,
                                "message": error.message,
                                "cmpCode": error.cmpCode,
                                "cmpMessage": error.cmpMessage
                            ])
                        } else {
                            result(nil)
                        }
                    }
                }
            }

        case "loadInterstitial":
            guard let adUnitId = args?["ad_unit_id"] as? String, !adUnitId.isEmpty else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing ad_unit_id", details: nil))
                return
            }
            DispatchQueue.main.async {
                self.retrieveInterstitial(adUnitId).load()
                result(nil)
            }

        case "isInterstitialReady":
            guard let adUnitId = args?["ad_unit_id"] as? String, !adUnitId.isEmpty else {
                result(false)
                return
            }
            DispatchQueue.main.async {
                result(self.retrieveInterstitial(adUnitId).isReady)
            }

        case "showInterstitial":
            guard let adUnitId = args?["ad_unit_id"] as? String, !adUnitId.isEmpty else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing ad_unit_id", details: nil))
                return
            }
            let placement = args?["placement"] as? String
            let customData = args?["custom_data"] as? String
            DispatchQueue.main.async {
                self.retrieveInterstitial(adUnitId).show(forPlacement: placement, customData: customData)
                result(nil)
            }

        case "setInterstitialExtraParameter":
            guard let adUnitId = args?["ad_unit_id"] as? String, !adUnitId.isEmpty,
                  let key = args?["key"] as? String, !key.isEmpty else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing ad_unit_id or key", details: nil))
                return
            }
            let value = args?["value"] as? String
            DispatchQueue.main.async {
                self.retrieveInterstitial(adUnitId).setExtraParameterForKey(key, value: value)
                result(nil)
            }

        case "loadRewardedAd":
            guard let adUnitId = args?["ad_unit_id"] as? String, !adUnitId.isEmpty else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing ad_unit_id", details: nil))
                return
            }
            DispatchQueue.main.async {
                self.retrieveRewardedAd(adUnitId).load()
                result(nil)
            }

        case "isRewardedAdReady":
            guard let adUnitId = args?["ad_unit_id"] as? String, !adUnitId.isEmpty else {
                result(false)
                return
            }
            DispatchQueue.main.async {
                result(self.retrieveRewardedAd(adUnitId).isReady)
            }

        case "showRewardedAd":
            guard let adUnitId = args?["ad_unit_id"] as? String, !adUnitId.isEmpty else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing ad_unit_id", details: nil))
                return
            }
            let placement = args?["placement"] as? String
            let customData = args?["custom_data"] as? String
            DispatchQueue.main.async {
                self.retrieveRewardedAd(adUnitId).show(forPlacement: placement, customData: customData)
                result(nil)
            }

        case "setRewardedAdExtraParameter":
            guard let adUnitId = args?["ad_unit_id"] as? String, !adUnitId.isEmpty,
                  let key = args?["key"] as? String, !key.isEmpty else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing ad_unit_id or key", details: nil))
                return
            }
            let value = args?["value"] as? String
            DispatchQueue.main.async {
                self.retrieveRewardedAd(adUnitId).setExtraParameterForKey(key, value: value)
                result(nil)
            }

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Initialization

    private func handleInitialize(pluginVersion: String, sdkKey: String, result: @escaping FlutterResult) {
        let trimmedKey = sdkKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            result(FlutterError(code: "INVALID_SDK_KEY", message: "AppLovin SDK key cannot be empty", details: nil))
            return
        }

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if ALSdk.shared().isInitialized {
                result(self.configurationDict(self.cachedConfiguration ?? ALSdk.shared().configuration))
                return
            }

            self.pendingInitResults.append(result)
            if self.isInitializing {
                return
            }
            self.isInitializing = true

            let testDeviceIds = self.pendingTestDeviceIds
            self.pendingTestDeviceIds = nil
            let adUnitIds = self.pendingInitAdUnitIds
            self.pendingInitAdUnitIds = nil

            let initConfig = ALSdkInitializationConfiguration(sdkKey: trimmedKey) { builder in
                builder.mediationProvider = ALMediationProviderMAX
                builder.pluginVersion = "Flutter-Native-\(pluginVersion)"
                if let testDeviceIds = testDeviceIds {
                    builder.testDeviceAdvertisingIdentifiers = testDeviceIds
                }
                if let adUnitIds = adUnitIds {
                    builder.adUnitIdentifiers = adUnitIds
                }
            }

            ALSdk.shared().initialize(with: initConfig) { [weak self] configuration in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.isInitializing = false
                    self.cachedConfiguration = configuration
                    let payload = self.configurationDict(configuration)
                    let waiters = self.pendingInitResults
                    self.pendingInitResults.removeAll()
                    for waiter in waiters {
                        waiter(payload)
                    }
                }
            }
        }
    }

    // MARK: - Ad Retrieval

    private func retrieveInterstitial(_ adUnitId: String) -> MAInterstitialAd {
        if let existing = interstitials[adUnitId] {
            return existing
        }
        let ad = MAInterstitialAd(adUnitIdentifier: adUnitId)
        ad.delegate = self
        ad.revenueDelegate = revenueProxy
        ad.setExtraParameterForKey("disable_auto_retries", value: "true")
        interstitials[adUnitId] = ad
        return ad
    }

    private func retrieveRewardedAd(_ adUnitId: String) -> MARewardedAd {
        if let existing = rewardedAds[adUnitId] {
            return existing
        }
        let ad = MARewardedAd.shared(withAdUnitIdentifier: adUnitId)
        ad.delegate = self
        ad.revenueDelegate = revenueProxy
        rewardedAds[adUnitId] = ad
        return ad
    }

    // MARK: - MAAdDelegate

    public func didLoad(_ ad: MAAd) {
        let format = ad.format
        if format == MAAdFormat.interstitial {
            sendEvent("OnInterstitialLoadedEvent", body: adDict(ad))
        } else if format == MAAdFormat.rewarded {
            sendEvent("OnRewardedAdLoadedEvent", body: adDict(ad))
        }
    }

    public func didFailToLoadAd(forAdUnitIdentifier adUnitIdentifier: String, withError error: MAError) {
        let body = errorDict(adUnitId: adUnitIdentifier, error: error)
        if interstitials[adUnitIdentifier] != nil {
            sendEvent("OnInterstitialLoadFailedEvent", body: body)
        } else if rewardedAds[adUnitIdentifier] != nil {
            sendEvent("OnRewardedAdLoadFailedEvent", body: body)
        }
    }

    public func didDisplay(_ ad: MAAd) {
        let format = ad.format
        if format == MAAdFormat.interstitial {
            sendEvent("OnInterstitialDisplayedEvent", body: adDict(ad))
        } else if format == MAAdFormat.rewarded {
            sendEvent("OnRewardedAdDisplayedEvent", body: adDict(ad))
        }
    }

    public func didFail(toDisplay ad: MAAd, withError error: MAError) {
        let body: [String: Any] = [
            "ad": adDict(ad),
            "error": errorDict(adUnitId: ad.adUnitIdentifier, error: error)
        ]
        let format = ad.format
        if format == MAAdFormat.interstitial {
            sendEvent("OnInterstitialAdFailedToDisplayEvent", body: body)
        } else if format == MAAdFormat.rewarded {
            sendEvent("OnRewardedAdFailedToDisplayEvent", body: body)
        }
    }

    public func didClick(_ ad: MAAd) {
        let format = ad.format
        if format == MAAdFormat.interstitial {
            sendEvent("OnInterstitialClickedEvent", body: adDict(ad))
        } else if format == MAAdFormat.rewarded {
            sendEvent("OnRewardedAdClickedEvent", body: adDict(ad))
        }
    }

    public func didHide(_ ad: MAAd) {
        let format = ad.format
        if format == MAAdFormat.interstitial {
            sendEvent("OnInterstitialHiddenEvent", body: adDict(ad))
        } else if format == MAAdFormat.rewarded {
            sendEvent("OnRewardedAdHiddenEvent", body: adDict(ad))
        }
    }

    // MARK: - MARewardedAdDelegate

    public func didRewardUser(for ad: MAAd, with reward: MAReward) {
        guard ad.format == MAAdFormat.rewarded else { return }
        var body = adDict(ad)
        body["rewardAmount"] = reward.amount
        body["rewardLabel"] = reward.label
        sendEvent("OnRewardedAdReceivedRewardEvent", body: body)
    }

    // MARK: - Revenue Callback

    private func handleRevenuePaid(_ ad: MAAd) {
        let format = ad.format
        if format == MAAdFormat.interstitial {
            sendEvent("OnInterstitialAdRevenuePaid", body: adDict(ad))
        } else if format == MAAdFormat.rewarded {
            sendEvent("OnRewardedAdRevenuePaid", body: adDict(ad))
        }
    }

    // MARK: - Serialization Helpers

    private func sendEvent(_ name: String, body: [String: Any]) {
        DispatchQueue.main.async {
            self.channel.invokeMethod(name, arguments: body)
        }
    }

    private func configurationDict(_ config: ALSdkConfiguration) -> [String: Any] {
        return [
            "countryCode": config.countryCode,
            "isTestModeEnabled": config.isTestModeEnabled,
            "consentFlowUserGeography": formatUserGeography(config.consentFlowUserGeography),
            "appTrackingStatus": formatTrackingStatus(config.appTrackingTransparencyStatus)
        ]
    }

    private func adDict(_ ad: MAAd) -> [String: Any] {
        return [
            "adUnitId": ad.adUnitIdentifier,
            "adFormat": ad.format.label,
            "networkName": ad.networkName,
            "networkPlacement": ad.networkPlacement,
            "creativeId": ad.creativeIdentifier ?? "",
            "placement": ad.placement ?? "",
            "revenue": ad.revenue,
            "revenuePrecision": ad.revenuePrecision,
            "latencyMillis": Int((ad.requestLatency * 1000.0).rounded()),
            "dspName": ad.dspName ?? ""
        ]
    }

    private func errorDict(adUnitId: String, error: MAError) -> [String: Any] {
        return [
            "adUnitId": adUnitId,
            "code": error.code.rawValue,
            "message": error.message,
            "mediatedNetworkErrorCode": error.mediatedNetworkErrorCode,
            "mediatedNetworkErrorMessage": error.mediatedNetworkErrorMessage
        ]
    }

    private func parseUserGeography(_ raw: String) -> ALConsentFlowUserGeography {
        switch raw.uppercased() {
        case "G": return .GDPR
        case "O": return .other
        default: return .unknown
        }
    }

    private func formatUserGeography(_ geo: ALConsentFlowUserGeography) -> String {
        switch geo {
        case .GDPR: return "G"
        case .other: return "O"
        default: return "U"
        }
    }

    private func formatTrackingStatus(_ status: ALAppTrackingTransparencyStatus) -> String {
        switch status {
        case .notDetermined: return "N"
        case .restricted: return "R"
        case .denied: return "D"
        case .authorized: return "A"
        default: return "U"
        }
    }
}
