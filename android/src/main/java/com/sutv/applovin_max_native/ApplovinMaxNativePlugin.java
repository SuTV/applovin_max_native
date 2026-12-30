package com.sutv.applovin_max_native;

import android.app.Activity;
import android.content.Context;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.text.TextUtils;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;

import com.applovin.mediation.MaxAd;
import com.applovin.mediation.MaxAdFormat;
import com.applovin.mediation.MaxAdListener;
import com.applovin.mediation.MaxAdRevenueListener;
import com.applovin.mediation.MaxError;
import com.applovin.mediation.MaxReward;
import com.applovin.mediation.MaxRewardedAdListener;
import com.applovin.mediation.ads.MaxInterstitialAd;
import com.applovin.mediation.ads.MaxRewardedAd;
import com.applovin.sdk.AppLovinCmpError;
import com.applovin.sdk.AppLovinMediationProvider;
import com.applovin.sdk.AppLovinPrivacySettings;
import com.applovin.sdk.AppLovinSdk;
import com.applovin.sdk.AppLovinSdkConfiguration;
import com.applovin.sdk.AppLovinSdkConfiguration.ConsentFlowUserGeography;
import com.applovin.sdk.AppLovinSdkInitializationConfiguration;
import com.applovin.sdk.AppLovinSdkUtils;

import java.lang.ref.WeakReference;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicBoolean;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;

public class ApplovinMaxNativePlugin implements
        FlutterPlugin,
        MethodCallHandler,
        ActivityAware {

    private static final String CHANNEL_NAME = "applovin_max_native";

    private MethodChannel channel;
    private Context applicationContext;
    private WeakReference<Activity> activityRef = new WeakReference<>(null);
    private final Handler mainHandler = new Handler(Looper.getMainLooper());

    private AppLovinSdk sdk;
    private boolean isInitializing = false;
    @Nullable
    private AppLovinSdkConfiguration cachedConfiguration;
    private final List<Result> pendingInitResults = new ArrayList<>();

    @Nullable
    private List<String> pendingTestDeviceIds;
    @Nullable
    private List<String> pendingInitAdUnitIds;

    private final Map<String, MaxInterstitialAd> interstitials = new HashMap<>(2);
    private final Map<String, MaxRewardedAd> rewardedAds = new HashMap<>(2);
    private final AdCallbacks adCallbacks = new AdCallbacks();

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        applicationContext = binding.getApplicationContext();
        // Lazily obtain AppLovinSdk when Dart configures or initializes the SDK so cold-start
        // MainActivity.onCreate() stays off AppLovin's eager initialization & GMS ad-id lookup.
        channel = new MethodChannel(binding.getBinaryMessenger(), CHANNEL_NAME);
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        if (channel != null) {
            channel.setMethodCallHandler(null);
            channel = null;
        }
        applicationContext = null;
        pendingInitResults.clear();
        interstitials.clear();
        rewardedAds.clear();
    }

    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding binding) {
        activityRef = new WeakReference<>(binding.getActivity());
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
        activityRef.clear();
    }

    @Override
    public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding binding) {
        activityRef = new WeakReference<>(binding.getActivity());
    }

    @Override
    public void onDetachedFromActivity() {
        activityRef.clear();
    }

    @Nullable
    private Activity getActiveActivity() {
        Activity activity = activityRef.get();
        if (activity == null || activity.isFinishing() || activity.isDestroyed()) {
            return null;
        }
        return activity;
    }

    @Nullable
    private AppLovinSdk getOrCreateSdk() {
        if (sdk == null && applicationContext != null) {
            sdk = AppLovinSdk.getInstance(applicationContext);
        }
        return sdk;
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull Result result) {
        switch (call.method) {
            case "initialize": {
                String pluginVersion = call.argument("plugin_version");
                String sdkKey = call.argument("sdk_key");
                handleInitialize(
                        pluginVersion != null ? pluginVersion : "1.0.0",
                        sdkKey != null ? sdkKey : "",
                        result
                );
                return;
            }
            case "isInitialized":
                result.success(sdk != null && sdk.isInitialized());
                return;

            case "getConfiguration":
                result.success(configurationMap(
                        cachedConfiguration != null
                                ? cachedConfiguration
                                : (sdk != null ? sdk.getConfiguration() : null)
                ));
                return;

            case "showMediationDebugger":
                if (sdk != null && sdk.isInitialized()) {
                    sdk.showMediationDebugger();
                }
                result.success(null);
                return;

            case "setHasUserConsent": {
                Boolean value = call.argument("value");
                AppLovinPrivacySettings.setHasUserConsent(Boolean.TRUE.equals(value));
                result.success(null);
                return;
            }
            case "hasUserConsent":
                result.success(AppLovinPrivacySettings.hasUserConsent());
                return;

            case "setDoNotSell": {
                Boolean value = call.argument("value");
                AppLovinPrivacySettings.setDoNotSell(Boolean.TRUE.equals(value));
                result.success(null);
                return;
            }
            case "isDoNotSell":
                result.success(AppLovinPrivacySettings.isDoNotSell());
                return;

            case "setUserId": {
                AppLovinSdk currentSdk = getOrCreateSdk();
                if (currentSdk != null) {
                    String userId = call.argument("value");
                    currentSdk.getSettings().setUserIdentifier(userId);
                }
                result.success(null);
                return;
            }
            case "setMuted": {
                AppLovinSdk currentSdk = getOrCreateSdk();
                if (currentSdk != null) {
                    Boolean muted = call.argument("value");
                    currentSdk.getSettings().setMuted(Boolean.TRUE.equals(muted));
                }
                result.success(null);
                return;
            }
            case "setVerboseLogging": {
                AppLovinSdk currentSdk = getOrCreateSdk();
                if (currentSdk != null) {
                    Boolean enabled = call.argument("value");
                    currentSdk.getSettings().setVerboseLogging(Boolean.TRUE.equals(enabled));
                }
                result.success(null);
                return;
            }
            case "setCreativeDebuggerEnabled": {
                AppLovinSdk currentSdk = getOrCreateSdk();
                if (currentSdk != null) {
                    Boolean enabled = call.argument("value");
                    currentSdk.getSettings().setCreativeDebuggerEnabled(!Boolean.FALSE.equals(enabled));
                }
                result.success(null);
                return;
            }
            case "setTestDeviceAdvertisingIds": {
                List<String> ids = call.argument("value");
                pendingTestDeviceIds = ids != null ? new ArrayList<>(ids) : null;
                result.success(null);
                return;
            }
            case "setInitializationAdUnitIds": {
                List<String> adUnitIds = call.argument("value");
                pendingInitAdUnitIds = adUnitIds != null ? new ArrayList<>(adUnitIds) : null;
                result.success(null);
                return;
            }
            case "setExtraParameter": {
                String key = call.argument("key");
                if (TextUtils.isEmpty(key)) {
                    result.error("INVALID_ARGS", "Extra parameter key cannot be empty", null);
                    return;
                }
                AppLovinSdk currentSdk = getOrCreateSdk();
                if (currentSdk != null) {
                    String value = call.argument("value");
                    currentSdk.getSettings().setExtraParameter(key, value);
                }
                result.success(null);
                return;
            }
            case "setTermsAndPrivacyPolicyFlowEnabled": {
                AppLovinSdk currentSdk = getOrCreateSdk();
                if (currentSdk != null) {
                    Boolean enabled = call.argument("value");
                    currentSdk.getSettings().getTermsAndPrivacyPolicyFlowSettings()
                            .setEnabled(Boolean.TRUE.equals(enabled));
                }
                result.success(null);
                return;
            }
            case "setPrivacyPolicyUrl": {
                AppLovinSdk currentSdk = getOrCreateSdk();
                if (currentSdk != null) {
                    String url = call.argument("value");
                    if (!TextUtils.isEmpty(url)) {
                        currentSdk.getSettings().getTermsAndPrivacyPolicyFlowSettings()
                                .setPrivacyPolicyUri(Uri.parse(url));
                    }
                }
                result.success(null);
                return;
            }
            case "setTermsOfServiceUrl": {
                AppLovinSdk currentSdk = getOrCreateSdk();
                if (currentSdk != null) {
                    String url = call.argument("value");
                    if (!TextUtils.isEmpty(url)) {
                        currentSdk.getSettings().getTermsAndPrivacyPolicyFlowSettings()
                                .setTermsOfServiceUri(Uri.parse(url));
                    }
                }
                result.success(null);
                return;
            }
            case "setConsentFlowDebugUserGeography": {
                AppLovinSdk currentSdk = getOrCreateSdk();
                if (currentSdk != null) {
                    String raw = call.argument("value");
                    currentSdk.getSettings().getTermsAndPrivacyPolicyFlowSettings()
                            .setDebugUserGeography(parseUserGeography(raw));
                }
                result.success(null);
                return;
            }
            case "hasSupportedCmp": {
                if (sdk == null || (!sdk.isInitialized() && !isInitializing)) {
                    result.success(false);
                    return;
                }
                result.success(sdk.getCmpService().hasSupportedCmp());
                return;
            }
            case "showCmpForExistingUser": {
                if (sdk == null || (!sdk.isInitialized() && !isInitializing)) {
                    result.success(cmpErrorMap(1, "AppLovin SDK is not initialized.", -1, ""));
                    return;
                }
                Activity activity = getActiveActivity();
                if (activity == null) {
                    result.success(cmpErrorMap(-1, "No active Android Activity.", -1, ""));
                    return;
                }
                AtomicBoolean replied = new AtomicBoolean(false);
                try {
                    sdk.getCmpService().showCmpForExistingUser(activity, (@Nullable AppLovinCmpError error) -> {
                        mainHandler.post(() -> {
                            if (!replied.compareAndSet(false, true)) {
                                return;
                            }
                            if (error == null) {
                                result.success(null);
                            } else {
                                int codeVal = error.getCode() != null ? error.getCode().getValue() : -1;
                                result.success(cmpErrorMap(
                                        codeVal,
                                        error.getMessage(),
                                        error.getCmpCode(),
                                        error.getCmpMessage()
                                ));
                            }
                        });
                    });
                } catch (RuntimeException e) {
                    if (replied.compareAndSet(false, true)) {
                        result.success(cmpErrorMap(-1, e.getMessage(), -1, ""));
                    }
                }
                return;
            }
            case "loadInterstitial": {
                String adUnitId = call.argument("ad_unit_id");
                if (TextUtils.isEmpty(adUnitId)) {
                    result.error("INVALID_ARGS", "Missing ad_unit_id", null);
                    return;
                }
                retrieveInterstitial(adUnitId).loadAd();
                result.success(null);
                return;
            }
            case "isInterstitialReady": {
                String adUnitId = call.argument("ad_unit_id");
                if (TextUtils.isEmpty(adUnitId)) {
                    result.success(false);
                    return;
                }
                result.success(retrieveInterstitial(adUnitId).isReady());
                return;
            }
            case "showInterstitial": {
                String adUnitId = call.argument("ad_unit_id");
                if (TextUtils.isEmpty(adUnitId)) {
                    result.error("INVALID_ARGS", "Missing ad_unit_id", null);
                    return;
                }
                Activity activity = getActiveActivity();
                if (activity == null) {
                    result.error("NO_ACTIVITY", "Cannot show interstitial without an active Activity", null);
                    return;
                }
                String placement = call.argument("placement");
                String customData = call.argument("custom_data");
                try {
                    retrieveInterstitial(adUnitId).showAd(placement, customData, activity);
                    result.success(null);
                } catch (RuntimeException e) {
                    result.error("SHOW_FAILED", e.getMessage(), null);
                }
                return;
            }
            case "setInterstitialExtraParameter": {
                String adUnitId = call.argument("ad_unit_id");
                String key = call.argument("key");
                if (TextUtils.isEmpty(adUnitId) || TextUtils.isEmpty(key)) {
                    result.error("INVALID_ARGS", "Missing ad_unit_id or key", null);
                    return;
                }
                String value = call.argument("value");
                retrieveInterstitial(adUnitId).setExtraParameter(key, value);
                result.success(null);
                return;
            }
            case "loadRewardedAd": {
                String adUnitId = call.argument("ad_unit_id");
                if (TextUtils.isEmpty(adUnitId)) {
                    result.error("INVALID_ARGS", "Missing ad_unit_id", null);
                    return;
                }
                retrieveRewardedAd(adUnitId).loadAd();
                result.success(null);
                return;
            }
            case "isRewardedAdReady": {
                String adUnitId = call.argument("ad_unit_id");
                if (TextUtils.isEmpty(adUnitId)) {
                    result.success(false);
                    return;
                }
                result.success(retrieveRewardedAd(adUnitId).isReady());
                return;
            }
            case "showRewardedAd": {
                String adUnitId = call.argument("ad_unit_id");
                if (TextUtils.isEmpty(adUnitId)) {
                    result.error("INVALID_ARGS", "Missing ad_unit_id", null);
                    return;
                }
                Activity activity = getActiveActivity();
                if (activity == null) {
                    result.error("NO_ACTIVITY", "Cannot show rewarded ad without an active Activity", null);
                    return;
                }
                String placement = call.argument("placement");
                String customData = call.argument("custom_data");
                try {
                    retrieveRewardedAd(adUnitId).showAd(placement, customData, activity);
                    result.success(null);
                } catch (RuntimeException e) {
                    result.error("SHOW_FAILED", e.getMessage(), null);
                }
                return;
            }
            case "setRewardedAdExtraParameter": {
                String adUnitId = call.argument("ad_unit_id");
                String key = call.argument("key");
                if (TextUtils.isEmpty(adUnitId) || TextUtils.isEmpty(key)) {
                    result.error("INVALID_ARGS", "Missing ad_unit_id or key", null);
                    return;
                }
                String value = call.argument("value");
                retrieveRewardedAd(adUnitId).setExtraParameter(key, value);
                result.success(null);
                return;
            }
            default:
                result.notImplemented();
        }
    }

    private void handleInitialize(String pluginVersion, String sdkKey, Result result) {
        String trimmedKey = sdkKey.trim();
        if (trimmedKey.isEmpty()) {
            result.error("INVALID_SDK_KEY", "AppLovin SDK key cannot be empty", null);
            return;
        }
        AppLovinSdk currentSdk = getOrCreateSdk();
        if (currentSdk == null) {
            result.error("NOT_ATTACHED", "Plugin is not attached to an engine", null);
            return;
        }
        if (currentSdk.isInitialized()) {
            result.success(configurationMap(
                    cachedConfiguration != null ? cachedConfiguration : currentSdk.getConfiguration()
            ));
            return;
        }

        pendingInitResults.add(result);
        if (isInitializing) {
            return;
        }
        isInitializing = true;

        AppLovinSdkInitializationConfiguration.Builder builder =
                AppLovinSdkInitializationConfiguration.builder(trimmedKey);
        builder.setMediationProvider(AppLovinMediationProvider.MAX);
        builder.setPluginVersion("Flutter-Native-" + pluginVersion);
        if (pendingTestDeviceIds != null) {
            builder.setTestDeviceAdvertisingIds(pendingTestDeviceIds);
            pendingTestDeviceIds = null;
        }
        if (pendingInitAdUnitIds != null) {
            builder.setAdUnitIds(pendingInitAdUnitIds);
            pendingInitAdUnitIds = null;
        }

        currentSdk.initialize(builder.build(), configuration -> mainHandler.post(() -> {
            isInitializing = false;
            cachedConfiguration = configuration;
            Map<String, Object> payload = configurationMap(configuration);
            List<Result> waiters = new ArrayList<>(pendingInitResults);
            pendingInitResults.clear();
            for (Result waiter : waiters) {
                waiter.success(payload);
            }
        }));
    }

    private MaxInterstitialAd retrieveInterstitial(String adUnitId) {
        MaxInterstitialAd ad = interstitials.get(adUnitId);
        if (ad == null) {
            ad = new MaxInterstitialAd(adUnitId);
            ad.setListener(adCallbacks);
            ad.setRevenueListener(adCallbacks);
            ad.setExtraParameter("disable_auto_retries", "true");
            interstitials.put(adUnitId, ad);
        }
        return ad;
    }

    private MaxRewardedAd retrieveRewardedAd(String adUnitId) {
        MaxRewardedAd ad = rewardedAds.get(adUnitId);
        if (ad == null) {
            ad = MaxRewardedAd.getInstance(adUnitId);
            ad.setListener(adCallbacks);
            ad.setRevenueListener(adCallbacks);
            rewardedAds.put(adUnitId, ad);
        }
        return ad;
    }

    private final class AdCallbacks implements
            MaxAdListener,
            MaxRewardedAdListener,
            MaxAdRevenueListener {
        // MaxAdListener

        @Override
        public void onAdLoaded(@NonNull MaxAd ad) {
            MaxAdFormat format = ad.getFormat();
            if (format == MaxAdFormat.INTERSTITIAL) {
                sendEvent("OnInterstitialLoadedEvent", adMap(ad));
            } else if (format == MaxAdFormat.REWARDED) {
                sendEvent("OnRewardedAdLoadedEvent", adMap(ad));
            }
        }

        @Override
        public void onAdLoadFailed(@NonNull String adUnitId, @NonNull MaxError error) {
            Map<String, Object> body = errorMap(adUnitId, error);
            if (interstitials.containsKey(adUnitId)) {
                sendEvent("OnInterstitialLoadFailedEvent", body);
            } else if (rewardedAds.containsKey(adUnitId)) {
                sendEvent("OnRewardedAdLoadFailedEvent", body);
            }
        }

        @Override
        public void onAdDisplayed(@NonNull MaxAd ad) {
            MaxAdFormat format = ad.getFormat();
            if (format == MaxAdFormat.INTERSTITIAL) {
                sendEvent("OnInterstitialDisplayedEvent", adMap(ad));
            } else if (format == MaxAdFormat.REWARDED) {
                sendEvent("OnRewardedAdDisplayedEvent", adMap(ad));
            }
        }

        @Override
        public void onAdDisplayFailed(@NonNull MaxAd ad, @NonNull MaxError error) {
            Map<String, Object> body = new HashMap<>(2);
            body.put("ad", adMap(ad));
            body.put("error", errorMap(ad.getAdUnitId(), error));

            MaxAdFormat format = ad.getFormat();
            if (format == MaxAdFormat.INTERSTITIAL) {
                sendEvent("OnInterstitialAdFailedToDisplayEvent", body);
            } else if (format == MaxAdFormat.REWARDED) {
                sendEvent("OnRewardedAdFailedToDisplayEvent", body);
            }
        }

        @Override
        public void onAdClicked(@NonNull MaxAd ad) {
            MaxAdFormat format = ad.getFormat();
            if (format == MaxAdFormat.INTERSTITIAL) {
                sendEvent("OnInterstitialClickedEvent", adMap(ad));
            } else if (format == MaxAdFormat.REWARDED) {
                sendEvent("OnRewardedAdClickedEvent", adMap(ad));
            }
        }

        @Override
        public void onAdHidden(@NonNull MaxAd ad) {
            MaxAdFormat format = ad.getFormat();
            if (format == MaxAdFormat.INTERSTITIAL) {
                sendEvent("OnInterstitialHiddenEvent", adMap(ad));
            } else if (format == MaxAdFormat.REWARDED) {
                sendEvent("OnRewardedAdHiddenEvent", adMap(ad));
            }
        }

        // MaxRewardedAdListener

        @Override
        public void onUserRewarded(@NonNull MaxAd ad, @NonNull MaxReward reward) {
            if (ad.getFormat() != MaxAdFormat.REWARDED) {
                return;
            }
            Map<String, Object> body = adMap(ad);
            body.put("rewardAmount", reward.getAmount());
            body.put("rewardLabel", reward.getLabel() != null ? reward.getLabel() : "");
            sendEvent("OnRewardedAdReceivedRewardEvent", body);
        }

        // MaxAdRevenueListener

        @Override
        public void onAdRevenuePaid(@NonNull MaxAd ad) {
            MaxAdFormat format = ad.getFormat();
            if (format == MaxAdFormat.INTERSTITIAL) {
                sendEvent("OnInterstitialAdRevenuePaid", adMap(ad));
            } else if (format == MaxAdFormat.REWARDED) {
                sendEvent("OnRewardedAdRevenuePaid", adMap(ad));
            }
        }
    }

    // Helpers

    private void sendEvent(String name, Map<String, Object> body) {
        mainHandler.post(() -> {
            if (channel != null) {
                channel.invokeMethod(name, body);
            }
        });
    }

    private Map<String, Object> configurationMap(@Nullable AppLovinSdkConfiguration config) {
        Map<String, Object> map = new HashMap<>(4);
        if (config != null) {
            map.put("countryCode", config.getCountryCode());
            map.put("isTestModeEnabled", config.isTestModeEnabled());
            map.put(
                    "consentFlowUserGeography",
                    formatUserGeography(config.getConsentFlowUserGeography())
            );
        }
        return map;
    }

    private Map<String, Object> adMap(MaxAd ad) {
        Map<String, Object> map = new HashMap<>(10);
        map.put("adUnitId", ad.getAdUnitId());
        map.put("adFormat", ad.getFormat().getLabel());
        map.put("networkName", ad.getNetworkName());
        map.put("networkPlacement", ad.getNetworkPlacement());
        map.put("creativeId", AppLovinSdkUtils.isValidString(ad.getCreativeId()) ? ad.getCreativeId() : "");
        map.put("placement", AppLovinSdkUtils.isValidString(ad.getPlacement()) ? ad.getPlacement() : "");
        map.put("revenue", ad.getRevenue());
        map.put("revenuePrecision", ad.getRevenuePrecision());
        map.put("latencyMillis", ad.getRequestLatencyMillis());
        map.put("dspName", AppLovinSdkUtils.isValidString(ad.getDspName()) ? ad.getDspName() : "");
        return map;
    }

    private Map<String, Object> errorMap(String adUnitId, MaxError error) {
        Map<String, Object> map = new HashMap<>(5);
        map.put("adUnitId", adUnitId);
        map.put("code", error.getCode());
        map.put("message", error.getMessage() != null ? error.getMessage() : "");
        map.put("mediatedNetworkErrorCode", error.getMediatedNetworkErrorCode());
        map.put(
                "mediatedNetworkErrorMessage",
                error.getMediatedNetworkErrorMessage() != null ? error.getMediatedNetworkErrorMessage() : ""
        );
        return map;
    }

    private Map<String, Object> cmpErrorMap(int code, @Nullable String message, int cmpCode, @Nullable String cmpMessage) {
        Map<String, Object> map = new HashMap<>(4);
        map.put("code", code);
        map.put("message", message != null ? message : "");
        map.put("cmpCode", cmpCode);
        map.put("cmpMessage", cmpMessage != null ? cmpMessage : "");
        return map;
    }

    private ConsentFlowUserGeography parseUserGeography(@Nullable String raw) {
        if ("G".equalsIgnoreCase(raw)) {
            return ConsentFlowUserGeography.GDPR;
        }
        if ("O".equalsIgnoreCase(raw)) {
            return ConsentFlowUserGeography.OTHER;
        }
        return ConsentFlowUserGeography.UNKNOWN;
    }

    private String formatUserGeography(@Nullable ConsentFlowUserGeography geo) {
        if (geo == ConsentFlowUserGeography.GDPR) {
            return "G";
        }
        if (geo == ConsentFlowUserGeography.OTHER) {
            return "O";
        }
        return "U";
    }
}
