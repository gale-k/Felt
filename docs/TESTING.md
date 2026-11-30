# Testing Felt locally

Use the shared Felt scheme and isolated DerivedData under `/private/tmp`. Commands below assume the project directory as the working directory. Choose available destination IDs on the current machine with `xcrun simctl list devices available` and `xcrun devicectl list devices`.

## Test coverage

- Unit tests exercise entry creation, editing and deletion, multiple entries on one day, store reopen, stable observations after definition edits and archiving, draft disk round trips, duplicate-safe retries, measurement bounds and missing values, daily habit completion, calendar boundaries and the two weighting methods for mood averages.
- The performance test groups 4,380 mood observations into 1,095 civil days. The reported time measures in-memory grouping on the selected target.
- UI tests exercise a mood check-in from Today, the journal reflecting that entry, editing it, saving and deleting a standalone note, and resuming a draft. UI test launches use `--uitesting-memory` to isolate the journal and draft. No automated UI tests should target the physical iPhone.

## Commands

```sh
felt_simulator_id='<SIMULATOR-UDID>'
felt_iphone_id='<IPHONE-UDID>'

xcodebuild -project Felt.xcodeproj -scheme Felt \
  -destination "id=$felt_simulator_id" \
  -derivedDataPath /private/tmp/felt-verify-ios -parallel-testing-enabled NO test

xcodebuild -project Felt.xcodeproj -scheme Felt \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath /private/tmp/felt-verify-mac -only-testing:FeltTests test

xcodebuild -project Felt.xcodeproj -scheme Felt \
  -destination "id=$felt_iphone_id" \
  -derivedDataPath /private/tmp/felt-verify-device build

xcrun devicectl device install app --device "$felt_iphone_id" \
  /private/tmp/felt-verify-device/Build/Products/Debug-iphoneos/Felt.app

xcrun devicectl device process launch --device "$felt_iphone_id" --terminate-existing com.galek.felt
```

The iPhone build uses the configured Apple Development signing team and requires the connected phone to be registered and trusted. Unlock it if iOS refuses a launch. Complete simulator tests and separately install and launch the app on the phone. For data safety and UX, keep personal records out of test fixtures and keep iCloud, HealthKit and system extensions out of verification claims until their relevant flows are exercised.

## First-release verification

On 30 November 2026, Xcode 27.0 built the signed iPhone app and installed and launched it on Kai’s paired physical iPhone. Native macOS passed ten unit and performance tests. The iPhone Air simulator on iOS 26.5 passed those ten tests and all four UI tests in a single run. The daily mood summary averaged 8 ms on the Mac and 9 ms on that simulator for the in-memory performance workload.

The iPhone 18 Pro Max simulator on iOS 27.0 passed the unit suite and the quick check-in and edit scenarios. Its earlier UI run encountered duplicate alert elements and an off-screen accessibility hit point. The alert query was updated before the passing iOS 26.5 run. The iPhone composer and the final Today layout on iPad mini were visually inspected in Simulator. Physical-iPhone verification covered installation and launch.
