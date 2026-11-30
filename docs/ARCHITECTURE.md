# Felt architecture

Felt is a local-first SwiftUI app for iPhone, iPad and native macOS. It has one shared app target. Watch, widgets and Shortcuts can be introduced as separate targets once the store and their data access paths are verified. The app has no third-party dependencies or service endpoints.

## Ownership

- `Felt/App` owns scene setup, the SwiftData container, navigation, commands and test-store selection.
- `Felt/Data` owns the versioned schema, starter library, observation snapshots and write operations. SwiftUI queries reflect committed changes.
- `Felt/Features` owns UI, presentation state and draft interactions. Analytics in Trace derives its results from observations.
- `Felt/Design` owns semantic colours, branding, mood glyphs and reusable components. Appearance and dashboard preferences are separate from journal history.

## Records and history

Entries store stable UUIDs, the instant of the entry, its recorded time zone, and creation and modification timestamps. The composer keeps the recorded clock for editing. Today and Lately group entries in the currently displayed calendar and time zone. Preferences and definitions are independent of recorded data. A mood's identity and category score, an emotion's selected intensity, activity details and a measurement's scale configuration are saved as historical observations. Renaming, recategorising, archiving or changing a definition affects future logging. Intentional historical reclassification requires an explicit operation. A missing measurement has no observation.

Definitions are independently editable and starter identities are repeatable. Habit completions use a stable habit identifier and civil-day key. Trend calculations use recorded values and name the weighting when multiple entries land on one day. Totals and averages are derived.

## Storage and future sync

The initial app opens a versioned local SwiftData store. The schema avoids database uniqueness constraints and required object relationships for eventual private CloudKit mirroring. App-owned IDs, related record IDs and explicit seeds make reconciliation possible without treating a remote record's arrival as a new local user action. A store-open failure is visible and leaves the existing store intact.

Before enabling sync, verify cloud schema initialization, independent device edits, retries and concurrent seeding, deletion propagation, account changes and configuration migrations. Keep raw HealthKit records out of the journal store and backups. Define attachment ownership, deferred download, file deletion and backup consistency before enabling multimedia sync. [Apple's SwiftData sync guide](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices)

The planned later schema areas include group and template libraries, attachments, goal history and milestones, important days, reminders and backup metadata. Each will be introduced with the feature that can exercise its read and write paths.
