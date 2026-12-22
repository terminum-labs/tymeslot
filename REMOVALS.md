# Terminum deployment

This recipe adapts [upstream Tymeslot](https://github.com/Tymeslot/tymeslot) v1.64.0; the upstream license and attribution still apply. Build the `terminum` target in `Dockerfile.docker`. Supply the attached `DATABASE_URL`, public `PHX_HOST`, durable generated `SECRET_KEY_BASE` and `DATA_ENCRYPTION_KEY`, and a generated 32–72-byte `TYMESLOT_OWNER_PASSWORD` with upper/lowercase letters, a digit and a symbol. Keep the keys unchanged across replacements. The generated password authenticates `owner@example.com`; the platform must deliver it privately or broker login. No public registration or first-visitor claim.

- Embedded PostgreSQL, the root setup script and the app volume are not used in this target. Migrations run against the attached PostgreSQL. Socket readiness uses libpq's full URL, as in [Terminum PR #1](https://github.com/terminum-labs/tymeslot/pull/1).
- Avatar, logo and theme-file storage writes are blocked, rather than accepting an upload that disappears on replacement.
- Oban's periodic cron is disabled, not replaced by a worker. Jobs can only progress while a container is running and has CPU. Don't rely on timed reminders, scheduled cleanup, token refresh, integration recovery or deadline-triggered reconciliation at zero instances.
- With no email provider, messages are discarded, including invites, password recovery, email verification and booking messages. Add a provider when these matter; adding a provider alone does not restore timely scheduled jobs.
- Deleted the standalone Outlook token-refresh script: it was not shipped or invoked by the release. The normal Outlook integration remains.
