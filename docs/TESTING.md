# Testing Felt locally

Use the shared Felt scheme and isolated DerivedData under `/private/tmp`. Commands below assume the project directory as the working directory. Choose available destination IDs on the current machine with `xcrun simctl list devices available` and `xcrun devicectl list devices`.

## Test coverage

- Unit tests exercise entry creation, editing and deletion, multiple entries on one day, store reopen, stable observations after definition edits and archiving, draft disk round trips, duplicate-safe retries, measurement bounds and missing values, daily habit completion, calendar boundaries and the two weighting methods for mood averages.
- The performance test groups 4,380 mood observations into 1,095 civil days. The reported time measures in-memory grouping on the selected target.
- UI tests exercise a mood check-in from Today, the journal reflecting that entry, editing it, saving and deleting a standalone note, and resuming a draft. UI test launches use `--uitesting-memory` to isolate the journal and draft. No automated UI tests should target the physical iPhone.

The tracking tests cover v1 store migration, grouped starter upgrades, archive and rename, independent style preferences, runtime symbol availability, attachment storage and keeping historical observations when definitions are merged. The UI suite checks grouped multi-selection, alias search, removing selections from a collapsed group and saving the same draft, plus independent selection-style previews. It also checks Today’s direct Edit action and verifies that a measurement slider stays unset when opened and that a value entered precisely reaches the journal.

Goal tests cover the current and best streak across date boundaries, duplicate logs, manual check-offs, private records, edits and deletions, and migration from a v5 journal. Backup and sync fixtures carry goal links. An iPhone simulator UI test creates a goal linked to Walking, logs that activity and checks the result in Grow and Today.

Reliability fixtures cover a download interrupted by a local deletion, stale editor snapshots, previously hidden entries after catalogue changes, recovery intent through a reopen, older habit payloads, targeted sync version refreshes, and dated goal links after tracking item merges. The measurement tests cover renamed series, revised scales and optional bounds. A simulator test compares the locked catalogue label before and after enabling a sensitive item.

The persistence fixtures check competing draft editors, duplicate-safe save retries and stale saves. Backup fixtures cover original-ID recovery in an established library, same-name conflicts, and dated replacements for both goal rules. Cloud fixtures cover download batch limits and replay after privacy changes, concurrent edits and remote deletions. Voice fixtures encode synthetic AAC audio with a nearly full draft. The simulator exercises group privacy Cancel and Save, and reconnecting an unavailable log item from Grow.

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

## Tracking selection verification

On 30 November 2026, the iOS 26.5 iPhone Air simulator passed all 14 unit and performance tests and six UI tests. The iPad mini simulator passed the selection style preview test at Accessibility Medium text size. The Mac passed all 14 unit and performance tests. The signed build installed and launched on the paired physical iPhone.

Apple’s installed symbol availability catalogue lists all 152 starter and group symbol assignments in the 2023 release or earlier. Runtime checks resolved the symbols on macOS and iOS Simulator. Simulator screenshots covered the light composer and search, dark style previews and larger iPad text. VoiceOver speech and physical haptics were outside these checks.

## Grouped logging verification

On 30 November 2026, Xcode 27.0 passed 16 unit and performance tests on macOS and on the iPhone 17 Pro Max simulator. The simulator also passed all eight UI tests, covering creation, editing, note entry, draft recovery, grouped selection and measurement entry. The iPad mini simulator passed Today’s edit flow and independent selection-style previews. The signed iPhone build installed and launched on the paired physical device.

The grouped composer, inline activities and alias search were inspected in light mode. Measurement controls and style previews were inspected in dark mode. Apple’s installed symbol catalogue confirms the 32 grouped preset symbols are available at the iOS 18 and macOS 15 minimums. Attachment persistence was tested in a temporary journal. Live media capture, VoiceOver speech, physical haptics and cross-device synchronisation were outside this verification.

## Tracking catalogue verification

The catalogue tests enumerate the required labels independently of the bundled JSON. They check default group placement, import every optional group, verify symbol availability and exercise partial import, shared selection, reruns, archiving, migration from v2 and the case of a custom definition already named Bad sleep. Template tests verify that later template edits or removal leave recorded notes intact.

On 30 November 2026, the full iPhone 17 Pro Max simulator run passed all ten UI tests. The final build passed the 21 unit and performance tests on macOS and iPhone Simulator and the two focused UI checks for Moon and sleep. Screenshots covered enabling one Moon phase and three independent sleep choices. Apple’s catalogue confirmed availability of all 308 distinct preset symbols at the deployment minimums. The final signed build installed and launched on the paired physical iPhone. Physical verification covered installation and launch. The SwiftData store uses local storage for these tests.

## Private tracking verification

Private tracking tests cover the two catalogue groups, measurement definitions, an existing v3 journal upgrade, marking historical entries, concealment, outbound filtering, and same-entry mood associations. The debug iPhone simulator uses an in-memory journal and a simulator-only authentication fixture for the unlock and relock flow.

The standard iOS build includes HealthKit. The development profile on this Mac lacks the entitlement and automatic provisioning reported no signed-in Xcode account. An explicit local build with `CODE_SIGN_ENTITLEMENTS=` and `-D FELT_WITHOUT_HEALTHKIT` leaves the Apple Health actions disabled and supports testing the rest of the app on the physical iPhone. Device authorisation and live HealthKit transfers remain unverified.

On 30 November 2026, 26 unit and performance tests passed on macOS and iPhone Simulator. The initial iPhone run passed the existing ten UI scenarios. The private-entry scenario passed after correcting its unlock selector and rechecking the bounded catalogue layout. The final focused simulator run passed both Circle tiles and private entry access and sharing. Captures confirmed the full activity labels and the ordinary empty state while private entries are locked. The iPad mini also passed the Circle tiles setting check. The final signed build without HealthKit installed and launched on the paired physical iPhone.
