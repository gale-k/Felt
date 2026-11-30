# Implementation checklist

[Requirements](REQUIREMENTS.md) preserves the complete project brief. The initial release establishes an offline workflow from check-in to history and summaries.

| Area | Status | Current scope and remaining work |
| --- | --- | --- |
| Foundation and visual identity | Implemented and verified | Shared native iPhone, iPad and macOS target, versioned local SwiftData store, original app icon, accessible mood labels, adaptive navigation and reusable design components. |
| Today | Partially implemented | Mood and quick-entry actions, recent journal, daily summary, streak and habit overview. Summary cards can be hidden and reordered. Goals, Health, important days and media actions come with their features. |
| Mood, emotion and activity definitions | Partially implemented | Editable starter library, custom labels, icons, colours and groups, favourites, reordering and archive or restore. Merge, replace, deletion with historical handling, recent use and standalone group management are open. |
| Measurement definitions | Partially implemented | Optional numeric bounds, step, unit, slider and stepper. Categorical and boolean types, structured durations, endpoint labels and input preferences are open. |
| Core logging | Partially implemented | Mood check-ins, standalone notes and observations, historical date and time, editing, duplication, deletion, one protected new-entry draft, tags, favourites and pins. Configurable workflow, location and event associations are open. |
| Lately | Partially implemented | Grouped journal, text search, date, mood and favourite filters, pinned entries, detail and entry sharing. Rich text, templates, attachments, calendar grid, Year in Pixels, memories, gallery and important days are open. |
| Grow | Partially implemented | Create, archive and restore daily habits, complete or undo today's completion, and see daily progress. Advanced scheduling, linked completion, goals, achievements and reminders are open. |
| Trace | Partially implemented | Date-range presets, daily mood chart and distribution, two average weighting modes, underlying mood entries, emotion and activity counts, measurement averages and journal totals. Correlations, period comparisons, richer visuals and reviews are open. |
| Apple ecosystem and synchronisation | Not started | Private iCloud activation and cross-device verification, HealthKit, Watch, widgets, App Intents and Shortcuts. |
| Security and data portability | Not started | Application lock, background privacy, portable backups, restore, imports, explicit exports and storage management. |
| Refinement | Partially implemented | System, light and dark appearance, expressive, line and emoji mood styles, scalable layouts and a core test suite. Further platform adaptation, accessibility audits and reliability testing are open. |

See [known issues](KNOWN_ISSUES.md) and [local testing](TESTING.md).
