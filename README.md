# applovin_max_native

Lightweight Flutter plugin wrapping the official native AppLovin MAX SDKs (`AppLovin-MAX-Swift-Package` `13.6.3` on iOS via Swift Package Manager, and `com.applovin:applovin-sdk:13.6.3` on Android via Gradle).

## Supported Features

- SDK initialization, hot-restart configuration query, mediation debugger
- Privacy & Google UMP / CMP (`hasSupportedCmp`, `showCmpForExistingUser`, `setHasUserConsent`, `setDoNotSell`, Terms & Privacy Flow flags)
- Test device advertising IDs, user ID, muted, verbose logging, creative debugger toggle
- Interstitial ads (load, ready check, show, extra parameters, all lifecycle + revenue callbacks)
- Rewarded ads (load, ready check, show, extra parameters, all lifecycle + reward + revenue callbacks)

## Usage

In `pubspec.yaml`:

```yaml
dependencies:
  applovin_max_native:
    git:
      url: https://github.com/SuTV/applovin_max_native.git
      ref: main
```

### iOS Host App Requirement

Ensure your host app's `ios/Runner.xcodeproj/project.pbxproj` includes `-ObjC` in `OTHER_LDFLAGS` for the `Runner` target (required by AppLovin MAX SDK when linked via Swift Package Manager):

```text
OTHER_LDFLAGS = (
  "$(inherited)",
  "-ObjC",
);
```
