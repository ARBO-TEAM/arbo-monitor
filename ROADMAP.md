# Roadmap

ARBO `0.1.0` completes the initial Blood `0.0.22` rewrite across all core monitoring, incident, notification, status page, ticket, probe location, PDF reporting, backup, and CLI workflows. This roadmap outlines intent without fixed delivery dates.

For released changes, see [CHANGELOG.md](CHANGELOG.md).

## Done in 0.1.0

- Pure zero-capability domain cores (`pkg/core`) with `pkg/verify` proofs for `incidents.step` and `maintenance.state`.
- Full HTTP, TCP, DNS, ICMP, and cron heartbeat monitoring with zero-query idle ticks and micro-batch commits.
- Accounts, sessions, invites, TOTP 2FA with pure Blood QR SVG, RBAC, and scoped `ak_` API keys.
- Maintenance windows, incidents, reclassification, post-mortems, and pure Blood SMTP plus webhook alerts (`json`, `discord`, `telegram`, `telegram_bot`, `ntfy`, `pagerduty`).
- Public bilingual (`EN` / `ID`) status pages, changelog, and bug ticket board with SEC-19/35 image sanitization and local/S3 storage.
- Remote probe locations (`al_` tokens, `arbo probe`, quorum verdict), A4 PDF reports, scheduled emails, and streaming WAL `TRUNCATE` backups.
- Rebranded React 19 SPA, `scratch` Docker image (~14.34 MB), CI workflow, benchmark runner, and Linux glibc memory tuning (`29.26 MiB` to `11.73 MiB` median under 500 active monitors).

## Next candidates

- Benchmark `PRAGMA cache_size = -2000` (2 MiB) against `bsqlite`'s default `-8192` KiB (8 MiB) to shrink active RAM further toward Monita's `5.30 MiB`.
- Track Blood `0.0.22+` runtime updates for `std.crypto`, `pkg/tls`, IPv6 outbound HTTP dialing, TLS 1.2 / `skip_tls_verify` support, and peer socket addresses.
- Offload active scheduler ticks and `/api/v1/probe/work` off the single-threaded reactor once non-blocking worker hooks are wired cleanly.
- Expand end-to-end automated browser tests across all tabs and admin settings inside CI.

## Future considerations

- Recurring maintenance windows and mandatory 2FA policies.
- Silent remote-probe alerts and per-location latency charts.
- Additional DNS record types beyond A/AAAA and Microsoft Teams Adaptive Card webhooks.
- Single sign-on (OIDC) and on-call escalation schedules.

Open an issue to discuss proposals before sending large pull requests.
