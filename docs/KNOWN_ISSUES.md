# Limits and open work

- The initial journal uses plain text and preserves a single automatically saved new-entry draft per device. Edits to saved entries require Save. The composer includes editable notes, built-in and custom templates, local attachments, a day calendar and filtered On this day memories. Rich text, a gallery and reusable important days are later work.
- Grow supports manual daily goals and goals linked to journal entries or log items. Advanced schedules, long-term goals, achievements and reminders are later work.
- Trace includes local mood trends, activity comparisons, measurement associations and a public summary. Advanced charts and historical reviews are later work.
- Private journal views use device authentication. Apple Health access is implemented for Sexual Activity. Manual backup and restore use iCloud Drive or another system-selected folder. CloudKit sync is implemented for active app sessions and awaits live verification. Automatic backups, Watch, widgets, Shortcuts and third-party journal imports are planned.
- Physical-device HealthKit permission and deduplication still require a signed profile that includes the capability. Validate Daylio import against documentation or an actual export before defining its parser.

## Provisioning for later capabilities

- For iCloud, associate the private container with Felt’s App ID and generate a CloudKit-capable development profile. Verify independent device edits, offline recovery, idempotent startup, attachment lifecycle and deletion propagation on entitled devices. See [iCloud Sync](ICLOUD_SYNC.md).
- For Apple Health, sign with an app-specific development profile that includes HealthKit. Test separate read and write permissions and overlapping samples with authorised test data.
- Watch, widgets and Shortcuts need target-specific signing and physical-device checks. Set up shared containers only once data access and privacy rules are defined.
