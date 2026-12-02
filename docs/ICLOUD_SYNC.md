# iCloud Sync

On each device signed into the same Apple Account, open **Settings → iCloud Sync** and turn on **Sync with iCloud**. Felt syncs automatically when it opens, after you save changes, and periodically while it is active. The same screen shows status, the last completed sync and **Sync Now**. The iCloud account must allow Felt to use its private database.

Felt uses the existing local journal during setup, offline and when sync is off. Sync carries saved entries, private entries, observations, attachments, habits and their log links, manual completions, tracking libraries and their selection settings, and writing templates. Each device calculates goal streaks from those saved records. Unfinished drafts, raw Apple Health readings and device appearance stay on their device. Your private entries still require Felt’s device-authenticated view. [Apple’s private CloudKit database](https://developer.apple.com/documentation/cloudkit/ckcontainer/privateclouddatabase) · [CloudKit asset encryption](https://developer.apple.com/documentation/cloudkit/encrypting-user-data)

Update Felt on all syncing devices. Goal records use a newer format to protect links and **Untick if logged** from older writers. Older Felt builds pause iCloud Sync when they encounter a protected goal record. The local journal remains available on those devices.

Switching Apple Accounts pauses the existing connection. Sign back into the account that enabled sync to resume. Turning sync off keeps the local journal. [Manual iCloud Drive backups](BACKUP.md) are separate recovery copies.

## Conflicts and retries

Felt uses the same logical CloudKit identity for an entry, a starter definition or a habit day on each device. Changes to different records merge independently. Concurrent edits to the same entry or habit prefer the later edit timestamp. Concurrent edits to the same tracking settings retain the cloud copy. Simultaneous template edits can leave two versions. Concurrent edit and delete keeps the changed copy, while a deletion made after sync propagates to the other devices. The next automatic pass retries operations interrupted by network or account problems.

The app keeps a local checkpoint separate from its SwiftData store. CloudKit writes use record change tags. Incoming privacy settings and tracking library records that affect privacy are applied together before journal downloads. Felt decodes, validates and commits journal downloads one batch at a time. If a download is interrupted or a local edit arrives, completed batches stay saved and Felt replays the earlier change cursor to reconcile the remaining records. The change cursor advances once all downloads in the pass have been reconciled. Journal text and attachments travel as CloudKit assets. Record digests and edit times use encrypted fields.

Ordinary journal saves and deletions refresh only the affected versions. Sync prepares upload and download assets in batches sized by record count and estimated payload size. Changes to the tracking library can re-evaluate older entries when privacy rules change.

## Signing and verification

Enable CloudKit for the Felt App ID `com.galek.felt` under the configured Apple Developer team and associate `iCloud.com.galek.felt`. The Xcode project includes that container in its iOS and macOS entitlements. An Apple Developer account and a profile authorised for the container are required for a live build. In the development environment, sync a test entry with an attachment and a completed habit so CloudKit can establish the `FeltSyncItem` record type and fields. Deploy the validated schema to production before distributing a production build. [Enable CloudKit in your app](https://developer.apple.com/documentation/cloudkit/enabling-cloudkit-in-your-app) · [Configure iCloud services in Xcode](https://developer.apple.com/documentation/xcode/configuring-icloud-services)

Test on two entitled devices with the same test Apple Account. Start with different local entries, allow both devices to sync, then check offline edits, simultaneous edits, deletion, attachment recovery and sign-out. For a media-heavy first sync, measure peak memory on the receiving device, interrupt the transfer after one batch and confirm that the remaining entries and assets arrive on retry. Local fixtures exercise record identity, batch sizing, replay and merge behaviour. A fallback build compiled with `FELT_WITHOUT_CLOUDKIT` keeps the sync toggle unavailable.
