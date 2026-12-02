# Backup and restore

Open **Settings → iCloud Backup**. Enter and confirm a backup password, or turn off encryption if you want an unencrypted file. Tap **Save Backup**, choose **iCloud Drive** in the system picker, then save. You can choose a local folder or an external drive from the same picker. Keep the password with your other recovery information. Felt does not store it.

A backup contains saved journal entries and their attachments, observations, habit history and log links, tracking definitions and groups, catalogue placements, logging exclusions, selection styles and writing templates. It includes private entries after device authentication. Unfinished drafts, device appearance preferences and raw Apple Health readings stay outside the backup. The same privacy policy continues to exclude private entries from general sharing and CSV.

On another device or after reinstalling, open **Settings → iCloud Backup → Choose Backup File** and select the file. Unlock the file if it has a password. The preview shows the backup date and counts before you choose **Restore Backup**. Restore adds missing entries and habits by their original IDs and keeps your existing edits. It also restores tracking settings when the local journal and habits are empty and the library still matches Felt’s current starters. Restoration preserves restricted entries and the recorded dates of habit completions.

When merging into an existing library, Felt can add missing public log items needed by restored goals. These items keep their original identities and appear under **Ungrouped** where grouping applies. If there’s an item with the same name, or a linked item is otherwise unavailable, the restore summary lists the goals that need attention. Open the goal in **Grow → Edit goal → Choose log items** and use **Choose replacement** on the unavailable item. The replacement matches logs dated from the time you save the goal, while earlier entries keep their original effect on the streak.

Backups are manual snapshots. The system handles uploading the saved file to iCloud Drive. Keep dated copies if you want more than one point in time. Use **iCloud Drive** on both devices with the same Apple Account to restore a cloud copy.

Use iCloud Sync for automatic updates between devices. An explicit restore can recover a deleted entry or goal on your other devices when sync runs. Felt still syncs later deletions. Keep a dated backup when you want a separate recovery copy. [iCloud Sync](ICLOUD_SYNC.md)

## Format

A versioned Felt JSON envelope contains a versioned snapshot. The optional password format uses PBKDF2-HMAC-SHA256 with 600,000 iterations and a 16-byte random salt, plus AES-256-GCM with a per-file nonce. The encrypted payload includes the whole snapshot, including the preview fields. The app uses a coordinated read for files selected from iCloud Drive. [Apple CryptoKit](https://developer.apple.com/documentation/cryptokit/aes/gcm) · [Apple document picker access](https://developer.apple.com/documentation/uikit/providing-access-to-directories)
