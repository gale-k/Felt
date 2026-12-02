# Private tracking in Felt

## Catalogue and layout

Open **Log → Add Group** and choose **Romance** or **Sexual wellbeing**. Select the activities you want or choose **Select All**. Both groups are optional and sensitive by default. Previously enabled Romance activities keep their identifiers and customisations. Use the catalogue to add missing Romance options to an existing group. **Argument** can be found under its existing **Arguments** definition. **Made up** is a search alias for **Reconciliation**.

The optional **Libido**, **Sexual satisfaction**, **Relationship satisfaction**, **Physical intimacy**, **Emotional intimacy**, and **Sexual discomfort** measurements use editable 0–10 scales. Unlock private records to see them in **Add Measurement**. Use them alongside activity choices or on their own.

**Settings → Appearance → Selection Styles** offers **Circle tiles** for emotions and activities independently. The design uses circular icon buttons, labels underneath, and grouped surfaces. Icon tiles and pills remain available.

## Sensitive groups

Manage an activity group in **Settings → Logging** or the tracking library. Authenticate with the device, turn on **Sensitive group**, then tap **Save** to apply it to the group and its history. **Conceal in logging** leaves the group out of the composer until you unlock and choose **Show concealed groups**. Shared activities follow the setting across all their placements, including older entries when you add an existing activity to a sensitive group. Entries already protected stay private if a group or activity later changes.

The lock button on Felt’s main screen opens a private session for the journal, calendar, editor, and Trace. Felt relocks private records when the window goes into the background and covers its inactive windows. Presets and templates remain in the local journal store. This is a device-authenticated view restriction. Full-database encryption beyond system storage protection is a separate feature.

Felt excludes an entire sensitive entry from entry sharing, Trace’s shared summary, journal CSV, and automatic memories. This includes its title, timestamps, notes, and attachments. The same policy denies data to widget and notification previews. This version has no widget or notification surfaces that read journal entries. Private entries still contribute to in-app associations while unlocked.

## Apple Health

On an iPhone or iPad with a HealthKit-capable build, open **Settings → Privacy → Apple Health**, unlock, and tap **Read from Apple Health**. It requests read access for Sexual Activity. Recent readings are shown temporarily within the app and cleared when you leave or lock. Felt leaves the originals in Apple Health and keeps HealthKit readings out of its journal database, reports, and exports.

To write a record, open a saved entry that includes **Sex**, unlock, then choose **Send Sexual Activity to Apple Health** from its actions. Choose protection used, protection not used, or leave it unspecified. This requests separate write access. Felt sends the timestamp and selected protection status. HealthKit stores the categorical value recommended by Apple. The entry ID supplies a stable sync identifier, and Felt checks for matching records it can read before writing. A record at the same instant from another app can only be checked if HealthKit gives Felt access to it. Saving or editing a journal entry has no automatic write side effect.

Apple Health requires the HealthKit entitlement in Felt’s provisioning profile. The standard iPhone build requests it. An explicitly compiled development build without the entitlement disables the Apple Health screen’s read action and the entry write action. Health data is never read or written by tests against a user's physical device. [Sexual Activity type](https://developer.apple.com/documentation/healthkit/hkcategorytypeidentifier/sexualactivity) · [HealthKit authorisation](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data) · [HealthKit sync identifiers](https://developer.apple.com/documentation/healthkit/hkmetadatakeysyncidentifier)
