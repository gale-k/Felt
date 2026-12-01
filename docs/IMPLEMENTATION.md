# Implementation checklist

[Requirements](REQUIREMENTS.md) preserves the complete project brief. The initial release establishes an offline workflow from check-in to history and summaries.

| Area | Status | Current scope and remaining work |
| --- | --- | --- |
| Foundation and visual identity | Implemented and verified | Shared native iPhone, iPad and macOS target, versioned local SwiftData store, original app icon, accessible mood labels, adaptive navigation and reusable design components. |
| Today | Partially implemented | Mood and quick-entry actions, direct editing of today’s check-in and entries, recent journal, daily summary, streak and habit overview. Summary cards can be hidden and reordered. Goals, Health, important days and media actions come with their features. |
| Mood, emotion and activity definitions | Partially implemented | Versioned starter catalogue, optional group previews and partial import, individual activity visibility per suggested group, editable labels, icons, colours and groups, favourites, reordering and archive or restore. The starter upgrade consolidates the legacy travel and weather sections and removes their redundant Places placements while retaining historical observations. Duplicate definitions can also be merged in Settings. See the [Daylio audit](DAYLIO_PARITY.md) for inventory and verification gaps. |
| Measurement definitions | Partially implemented | Optional numeric bounds, step, unit, slider and stepper. Duration presets use hours or minutes. Categorical and boolean measurement types, structured durations, endpoint labels and input preferences are open. |
| Core logging | Partially implemented | Mood check-ins, standalone notes and observations, historical date and time, editing, duplication, deletion, one protected new-entry draft, tags, favourites and pins. Grouped icon tiles or wrapping pills, inline search, group visibility and ordering, sliders, built-in and custom writing templates, photo and file attachments, voice notes and suggested entry-level important-day labels. Location and reusable event associations are open. |
| Lately | Partially implemented | Grouped journal, text and activity search, day calendar, mood and favourite filters, pinned entries, detail, entry sharing and CSV export. Today has privacy-filtered anniversary memories. Rich text, Year in Pixels, gallery and reusable important days are open. |
| Grow | Partially implemented | Create, archive and restore daily habits, start a suggested habit, complete or undo today's completion, and see daily progress. Advanced scheduling, linked completion, goals, achievements and reminders are open. |
| Trace | Partially implemented | Date ranges, daily mood, weighting modes, activity counts, measurements, same-entry mood associations and a filtered shared summary. Period comparisons, richer visuals and reviews are open. |
| Apple ecosystem and synchronisation | Partially implemented | Optional HealthKit Sexual Activity needs capable signing. iCloud Sync, Watch, widgets, App Intents and Shortcuts are open. |
| Security and data portability | Partially implemented | Device authentication for sensitive entries, scene covering, and one privacy policy for sharing, memories and CSV. Versioned backups support optional password encryption, previews and merge restoration. Automatic backups, retention, full app lock, third-party imports and storage management are open. See [Backup and restore](BACKUP.md). |
| Refinement | Partially implemented | System, light and dark appearance, expressive, line and emoji mood styles, scalable layouts and a core test suite. Further platform adaptation, accessibility audits and reliability testing are open. |

See [known issues](KNOWN_ISSUES.md) and [local testing](TESTING.md).
