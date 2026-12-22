# Terminum deployment

This recipe adapts [upstream Tymeslot](https://github.com/Tymeslot/tymeslot) v1.64.0; the upstream license and attribution still apply. Build the `terminum` target in `Dockerfile.docker` and attach PostgreSQL as `DATABASE_URL`. Read the one-time setup code in the private deployment logs and claim the owner at `/api/setup-owner`. The code is stored as a hash, expires after 24 hours, rotates while unclaimed on each boot, and is cleared on use. Sessions and encryption keys persist in PostgreSQL. On upgrades supply the existing `SECRET_KEY_BASE`, `DATA_ENCRYPTION_KEY`, and public URL settings for the first boot to retain continuity.

- The generated data-encryption key lives in the same PostgreSQL database as the credentials it protects. Anyone with access to the database or a backup also has the key: this encryption does not protect against a database leak. To keep externally managed data-encryption keys out of PostgreSQL, supply them via `DATA_ENCRYPTION_KEYS` from the first boot and leave `DATA_ENCRYPTION_KEY` unset. The single-key variable is imported for upgrade continuity; switching to an external keyring does not erase keys already stored in the database or its backups.
- The claim POST sets the public origin. Admins can edit it at `/admin/deployment`; edits require a restart.

- Embedded PostgreSQL, the root setup script and the app volume are not used in this target. Migrations run against the attached PostgreSQL. Socket readiness uses libpq's full URL, as in [Terminum PR #1](https://github.com/terminum-labs/tymeslot/pull/1).
- Avatar, logo and theme-file storage writes are blocked, rather than accepting an upload that disappears on replacement.
- Oban's periodic cron is disabled, not replaced by a worker. Jobs can only progress while a container is running and has CPU. Don't rely on timed reminders, scheduled cleanup, token refresh, integration recovery or deadline-triggered reconciliation at zero instances.
- With no email provider, messages are discarded, including invites, password recovery, email verification and booking messages. Add a provider when these matter; adding a provider alone does not restore timely scheduled jobs.
- Deleted the standalone Outlook token-refresh script: it was not shipped or invoked by the release. The normal Outlook integration remains.
