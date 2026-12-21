# Xcode Project, Targets & Schemes

The workspace centers on [`LuasWatch.xcodeproj`](../LuasWatch.xcodeproj) alongside two local Swift Packages (`LuasAPI` and `LuasApp`).

- **Current Marketing Version**: `3.0` (`MARKETING_VERSION = 3.0`)
- **Current Build Number**: `137` (`CURRENT_PROJECT_VERSION = 137`)
- **Deployment Targets**: iOS `18.6` (`IPHONEOS_DEPLOYMENT_TARGET = 18.6`), watchOS `11.5` (`WATCHOS_DEPLOYMENT_TARGET = 11.5`)
- **Swift Packages Toolchain**: `swift-tools-version: 6.0` (targeting `.iOS(.v18)`, `.watchOS(.v11)`, `.macOS(.v15)`)

---

## Xcode Targets

| Target | Type | Bundle Identifier | Role |
| --- | --- | --- | --- |
| `LuasWatchiOS` | iOS App | `ie.mapps.LuasWatch` | Primary unified iOS + watchOS app (embeds `LuasWatch Watch App.app` inside `Watch/`) |
| `LuasWatch Watch App` | watchOS App | `ie.mapps.LuasWatch.watchkitapp` | Standalone Apple Watch app (`WKRunsIndependentlyOfCompanionApp = YES`, embeds complications) |
| `LuasWatchComplicationsExtension` | WidgetKit Extension | `ie.mapps.LuasWatch.watchkitapp.LuasWatchComplications` | Circular and corner watch face launcher complications |
| `LuasWatch` | Legacy watchOS Container (`watchapp2-container`) | `ie.mapps.LuasWatch` | Pre-3.0 watch-only App Store container shell (kept for watch-only legacy builds/schemes) |
| `LuasWatchiOSTests` | iOS Unit Test Bundle | `ie.mapps.LuasWatchiOSTests` | Unit tests hosted by `LuasWatchiOS` |
| `LuasWatchiOSUITests` | iOS UI Test Bundle | `ie.mapps.LuasWatchiOSUITests` | XCUITest end-to-end navigation tests for `LuasWatchiOS` |
| `LuasWatch Watch AppTests` | watchOS Unit Test Bundle | `ie.mapps.LuasWatch-Watch-AppTests` | SwiftData unit tests hosted by `LuasWatch Watch App` |
| `LuasWatch Watch AppUITests` | watchOS UI Test Bundle | `ie.mapps.LuasWatch-Watch-AppUITests` | Xcode-generated boilerplate watchOS UI test target |

---

## Schemes

Shared schemes live in `LuasWatch.xcodeproj/xcshareddata/xcschemes/`, and Xcode also exposes auto-generated package schemes:

| Scheme | Primary Target | Test Targets Included | When to Use |
| --- | --- | --- | --- |
| `LuasWatchiOS` | `LuasWatchiOS.app` (embeds Watch App & Complications) | `LuasWatchiOSTests`, `LuasWatchiOSUITests` | Primary development, iOS simulator/device runs, CI iOS tests, and `fastlane ios beta_ios` TestFlight builds |
| `LuasWatch Watch App` | `LuasWatch Watch App.app` | `LuasWatch Watch AppTests`, `LuasWatch Watch AppUITests` | Watch simulator/device runs and CI watchOS unit tests |
| `LuasWatchComplicationsExtension` | `LuasWatchComplicationsExtension.appex` | None | Debugging watchOS WidgetKit complications directly |
| `LuasWatch` | `LuasWatch.app` (legacy watch container) | None | Legacy watch-only archive (`fastlane ios beta`) |
| `LuasAPI` *(SwiftPM)* | `LuasAPI` library | `LuasAPITests` | Fast macOS/simulator package testing (`swift test --package-path LuasAPI`) |
| `LuasApp` *(SwiftPM)* | `LuasApp` library | `LuasAppTests` | Fast macOS/simulator package testing (`swift test --package-path LuasApp --no-parallel`) |

---

## Entitlements & Capabilities

Both `LuasWatchiOS/LuasWatchiOS.entitlements` and `LuasWatch Watch App/LuasWatch Watch App.entitlements` configure identical CloudKit and push entitlements:
- **iCloud Services**: `CloudKit`
- **iCloud Container**: `iCloud.ie.mapps.LuasWatch`
- **APS Environment**: `development` (automatically rewritten to `production` by Xcode/App Store distribution signing)

Key `Info.plist` entries:
- `ITSAppUsesNonExemptEncryption = false` (both iOS and watchOS)
- `UIBackgroundModes = [remote-notification]` (for CloudKit sync pushes)
- `UILaunchStoryboardName = LaunchScreen` and `UIUserInterfaceStyle = Dark` (iOS)
- Location usage descriptions (`NSLocationWhenInUseUsageDescription`, etc.) generated via build settings (`GENERATE_INFOPLIST_FILE = YES`)

---

## Local Signing Configuration

Simulator builds and CI tests do not require an Apple Developer Team ID. To build for a physical device or archive for TestFlight locally, copy [`LocalSigning.xcconfig.example`](../LocalSigning.xcconfig.example) to `LocalSigning.xcconfig` (gitignored) and set `DEVELOPMENT_TEAM`:

```sh
cp LocalSigning.xcconfig.example LocalSigning.xcconfig
# Edit LocalSigning.xcconfig and set DEVELOPMENT_TEAM = <YOUR_TEAM_ID>
```

`LuasWatch.xcodeproj` includes `LocalSigning.xcconfig` optionally via [`Signing.xcconfig`](../Signing.xcconfig) (`#include?`), so fresh clones and CI runners build cleanly when `LocalSigning.xcconfig` is absent.

---

## Release Automation (Fastlane)

Release lanes are defined in [`fastlane/Fastfile`](../fastlane/Fastfile) with Ruby pinned to `3.4.4` in [`.ruby-version`](../.ruby-version) and gems locked in [`Gemfile.lock`](../Gemfile.lock):

| Lane | Command | Purpose |
| --- | --- | --- |
| `beta_ios` | `bundle exec fastlane ios beta_ios` | Increments build number, archives & exports `LuasWatchiOS` (`generic/platform=iOS`, `app-store`) to `build/ios/LuasWatchiOS.ipa`, uploads that explicit IPA to TestFlight for `ie.mapps.LuasWatch`, commits the version bump, tags `testflight-ios-<build>`, and pushes |
| `beta` | `bundle exec fastlane ios beta` | Legacy watchOS-only TestFlight upload using the `LuasWatch` scheme (`generic/platform=watchOS`) |
| `test` | `bundle exec fastlane ios test` | Legacy Fastlane test lane referencing the pre-SPM `LuasKitTests` scheme (superseded by `.github/workflows/ios.yml`) |

Required environment variables for TestFlight uploads (using the gitignored `.p8` key stored in `fastlane/`):
- `TESTFLIGHT_KEY_ID`
- `TESTFLIGHT_KEY_ISSUER_ID`
- `TESTFLIGHT_KEY_FILENAME`

Optional Fastlane [`Appfile`](../fastlane/Appfile) environment variables (if not using API key auth alone):
- `FASTLANE_USER` (Apple ID email)
- `FASTLANE_ITC_TEAM_ID` (App Store Connect Team ID)
- `FASTLANE_TEAM_ID` (Developer Portal Team ID)
