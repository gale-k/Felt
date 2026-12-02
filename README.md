# Felt

**Life, as it feels.**

Felt is a private, offline SwiftUI journal and wellbeing tracker for iPhone, iPad and Mac. Log a mood in a few taps, keep a note on its own, or add emotions, activities and measurements. Lately holds your journal and its history. Trace looks back over recorded mood, and Grow tracks daily goal streaks.

In **Grow → New goal**, you can check off a goal yourself or link it to any journal entry or selected log items. Matching entries count once per day from the day the goal started. Grow shows your current and best streak, and Today shows how many goals you’ve completed.

For a goal like **No smoking**, select the relevant log item and turn on **Untick if logged**. Check off the goal yourself. Saving any selected item clears that day’s checkmark until you remove the matching item from the log.

## Getting started

Open `Felt.xcodeproj` and select the shared **Felt** scheme. Choose an iPhone or iPad simulator, My Mac or a signed iPhone destination. The initial development baseline is Xcode 27.0. The deployment targets are iOS and iPadOS 18 and macOS 15. The app has no external package dependencies.

The app begins with a starter tracking library and an empty journal. Use **Add Group** in the logger to browse 28 activity groups and enable the suggestions you want. Use Settings to edit definitions, create writing templates, choose a mood icon style and configure Today. Emotions and activities appear in one searchable composer, with independent icon tile, circle tile or pill preferences. Edit an existing check-in directly from Today. Changing a definition leaves already recorded observations readable with their historical details.

In **Log**, press and hold an emotion or activity to edit it, or hold and drag it onto another tile to change the group’s order. Use **Edit activities** to find an existing activity. **Settings → Tracking library** also lets you edit groups. When choosing an icon, browse Felt’s themed collections, open **All Symbols** for thousands more, search by name or subject, or import an image.

Use **Settings → iCloud Backup** to save a restorable copy of your journal to iCloud Drive. Backups include attachments and habit history, with optional password encryption. [Backup and restore guide](docs/BACKUP.md)

A CloudKit-capable build also offers **Settings → iCloud Sync** for automatic journal and library updates across devices using the same Apple Account. [iCloud Sync guide](docs/ICLOUD_SYNC.md)

For iPhone installation, use Xcode automatic development signing for `com.galek.felt` with a team and development profile that include the phone. See the local [verification procedures](docs/TESTING.md).

## Project notes

- [Complete requirements](docs/REQUIREMENTS.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Design](docs/DESIGN.md)
- [Emotion and activity selection](docs/TRACKING-SELECTION.md)
- [Private tracking and Apple Health](docs/PRIVATE_TRACKING.md)
- [Daylio tracking parity audit](docs/DAYLIO_PARITY.md)
- [Implementation checklist](docs/IMPLEMENTATION.md)
- [Decisions](docs/DECISIONS.md)
- [Known limits and open work](docs/KNOWN_ISSUES.md)
