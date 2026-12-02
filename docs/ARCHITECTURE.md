# Felt architecture

Felt is a local-first SwiftUI app for iPhone, iPad and native macOS. It has one shared app target. Watch, widgets and Shortcuts can be introduced as separate targets once the store and their data access paths are verified. The app has no third-party dependencies or service endpoints.

## Ownership

- `Felt/App` owns scene setup, the SwiftData container, navigation, commands and test-store selection.
- `Felt/Data` owns the versioned schema, starter library, observation snapshots and write operations. SwiftUI queries reflect committed changes.
- `Felt/Features` owns UI, presentation state and draft interactions. Analytics in Trace derives its results from observations.
- `Felt/Design` owns semantic colours, branding, mood glyphs and reusable components. Appearance and dashboard preferences are separate from journal history.

## Records and history

Entries store stable UUIDs, the instant of the entry, its recorded time zone, and creation and modification timestamps. The composer keeps the recorded clock for editing. It keeps unsaved edits open if the saved entry changed or was deleted while the composer was open. Today and Lately group entries in the currently displayed calendar and time zone. Preferences and definitions are independent of recorded data. A mood's identity and category score, an emotion's selected intensity, activity details and a measurement's scale configuration are saved as historical observations. Renaming, recategorising, archiving or changing a definition affects future logging. Intentional historical reclassification requires an explicit operation. A missing measurement has no observation.

The on-device draft has one active editor. Closing the editor releases the draft for another Felt window. Retrying a save with the same entry ID and content keeps the existing row. If the saved version differs, the editor can keep the draft as a separate entry.

Definitions are independently editable and starter identities are repeatable. Manual habit completions use a stable habit identifier and civil-day key. Optional log links use definition IDs and derive completed days from non-private journal snapshots in their recorded time zones. A manual check and multiple matching entries on the same date count as one day. Editing or deleting an entry recalculates the streak. Trend calculations use recorded values and name the weighting when multiple entries land on one day. Totals and averages are derived.

The v2 schema adds tracking groups and a selection preferences record. Current emotion and activity definitions keep their typed group name so v1 definitions need no relationship rewrite. Renaming a group updates its members in one save. The seed revision and new defaults also commit together. The grouped composer, search and summaries edit one draft through its binding. Photos, voice notes and files are bounded and stored as optional snapshot fields so earlier saved entries and drafts still decode. For later sync, groups and preferences have stable identifiers and defaulted primitive attributes. [Selection workflow and upgrade](TRACKING-SELECTION.md)

The v3 schema adds catalogue bindings, secondary activity placements and reusable writing templates. The bundled catalogue has permanent keys and source classifications. A binding ties a preset to its existing or newly inserted UUID so later imports reuse the same definition after a rename. Secondary placements store group and definition IDs and share the primary definition’s selection state. Observations still store one immutable snapshot per selected definition. Templates copy plain text into a draft when inserted. [Catalogue inventory and evidence](DAYLIO_PARITY.md)

The v4 schema adds group privacy preferences. Optional privacy flags within journal snapshots and drafts preserve earlier payload compatibility. A shared projection restricts sensitive entries in public previews, exports and reports, and enables them in the local journal and statistics during a device-authenticated session. Copies of HealthKit readings are held in memory and cleared when the private session ends. [Sensitive tracking and Apple Health](PRIVATE_TRACKING.md)

The v5 schema adds optional logging exclusions keyed by group and activity IDs. They let the suggested group editor hide an individual placement while retaining its definition, membership, history and privacy classification. Existing libraries start with their current placements enabled.

The v9 schema adds dated goal item replacements. If a selected log item is merged into another item, later logs for the retained item follow the goal. Earlier observations keep their original identities and effects.

## Storage and iCloud Sync

The v8 schema adds local restore intent records. Felt saves them with the recovered entries and goals, then uses them to reconcile previously deleted records with iCloud. These records stay on the restoring device.

Felt always opens its existing local SwiftData store. iCloud Sync exchanges logical records with a private CloudKit zone, using app-owned IDs and the values used for portable backups. A local checkpoint records the Apple Account, last settled digests and CloudKit change cursor. It lives separately from the journal. A store-open failure is visible and leaves the existing store intact.

Before enabling sync for a release, verify the CloudKit schema, independent device edits, retries, offline edits, attachment transfers and account changes with two entitled installations. HealthKit readings stay outside the journal, backups and sync. [Setup and conflict rules](ICLOUD_SYNC.md)

The planned later schema areas include advanced goal history and milestones, reusable important days, reminders and backup metadata. Each will be introduced with the feature that can exercise its read and write paths.
