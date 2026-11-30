# Limits and open work

- The initial journal uses plain text and preserves a single automatically saved new-entry draft per device. Edits to saved entries require Save. Rich text, templates, attachments, audio, gallery, memories and important days are later work.
- Grow begins with manually completed daily habits. Advanced schedules, activity-linked completion, goals, achievements and reminders are later work.
- Trace begins with local mood trends and baseline summaries. Correlations, advanced charts, comparisons, historical reviews and shareable exports are later work.
- iCloud, Apple Health, Watch, widgets, Shortcuts, device authentication, backups, restoration and imports are planned. The initial application does not request these capabilities or permissions.
- Before enabling HealthKit, verify availability, the intended read categories, sample deduplication and separate privacy boundaries. Validate Daylio import against documentation or an actual export before defining its parser.

## Provisioning for later capabilities

- For iCloud, add private CloudKit and remote notification capabilities with the configured developer team. Create and initialize the chosen container before enabling sync in the model configuration. Verify independent device edits, offline recovery, idempotent startup, attachment lifecycle and deletion propagation.
- For Apple Health, add the relevant HealthKit entitlements and usage descriptions when the integration is implemented. Test read permission and overlapping samples on an authorised iPhone before presenting summaries.
- Watch, widgets and Shortcuts need target-specific signing and physical-device checks. Set up shared containers only once data access and privacy rules are defined.
