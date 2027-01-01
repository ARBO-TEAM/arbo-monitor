# Changelog

All notable changes to ARBO are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.11] - 2027-01-01

Tunes SQLite page/statement caches and `http.Client.Reactor` buffers to cut active 500-monitor `top` RSS by `10.1%` (`12.05` -> `10.83 MiB`) and `docker stats` median memory by `6.9%` (`6.79` -> `6.32 MiB`) with zero extra binary size.

### Changed

- Lowered `PRAGMA cache_size` in `ensure_pragmas()` (`pkg/server/src/app.blood`) from `-1024` (1 MiB) to `-256` (256 KiB), matching the ~667 KB 500-monitor SQLite database footprint.
- Lowered `sql.sqlite.Open` `stmt_cache` in `pkg/server/src/app.blood` from the default LRU cap of `64` to `16`.
- Tuned `http.ClientReactorConfig` in `pkg/server/src/main.blood`: `read_chunk_bytes: 4_096` (from `16_384`), `max_idle_per_host: 2` (from `4`), and `max_idle_total: 4` (from `16`).
- Under 500 HTTP monitors / 60 s (`--warm 60 --measure 120`): `docker stats` median dropped from `6.79 MiB` to `6.32 MiB` (max `7.62 MiB`), `top` RSS median from `12.05 MiB` to `10.83 MiB` (max `10.87 MiB`), CPU median from `0.52%` to `0.45%` (mean `0.48%`), and start median stayed `0.699 s` (`500` checks/min, `0` failed, binary `6.69 MB`, image `8.54 MB`).

## [0.1.10] - 2027-01-01

Toolchain upgrade from Blood `0.0.27` to `0.0.30` (zero code changes needed), shrinking the static binary by `9.8%` to `6.69 MB`, Docker image to `8.54 MB`, idle RSS by `12.6%` to `7,896 kB` (below Monita `v1.4.1`), and active 500-monitor RSS to a new low of `12.05 MiB`.

### Changed

- Upgraded Blood toolchain pin from `0.0.27` to `0.0.30` in `workspace.blood`, `package.lock`, `Dockerfile`, `.github/workflows/ci.yml`, and `.github/workflows/release.yml` (verified SHA-256).
- Brings Blood `0.0.28`–`0.0.30` improvements including LLVM `-Oz` shared string-append/SSO-pack helpers, cold `optsize` placement, zero-copy first HTTP response chunk, pooled TLS 1.3 retry survival, in-place WAL append refresh, skipped redundant shared-WAL checkpoint syncs, IPv6 dialing in `pkg/http` (`fetch`/`ClientFetch`/`HttpStream`), `sql.sqlite` writer-reopen recovery, and `trim_heap` cache flushing.
- Static Linux musl binary shrunk from `7.42 MB` (`7,420,032 B`) to `6.69 MB` (`6,693,120 B`, `-28.6%` vs Monita `v1.4.1`'s `9.38 MB`).
- Docker image (`inspect`) shrunk from `9.26 MB` (`9,264,162 B`) to `8.54 MB` (`8,537,250 B`, `-11.2%` vs Monita `v1.4.1`'s `9.61 MB`); unpacked (`export`) `8.57 MB` (`8,566,784 B`).
- Idle `VmRSS` dropped from `9,036 kB` to `7,896 kB` (`RssAnon: 2,660 kB`, `RssFile: 5,236 kB`, `VmSize: 17,136 kB`, `1` thread), `724 kB` (`8.4%`) lower than Monita `v1.4.1`'s `8,620 kB`.
- Under 500 HTTP monitors / 60 s (`--warm 60 --measure 120`): `docker stats` median `6.79 MiB` (max `7.01 MiB`), `top` RSS median `12.05 MiB` (max `12.15 MiB`, new low), CPU mean `0.42%` (median `0.52%`), start median `0.699 s` (`500` checks/min, `0` failed).
- Kept `ensure_pragmas()` because `anomalyco/blood#2657` and `#3982` remain open.

## [0.1.9] - 2026-12-30

Toolchain upgrade to Blood `0.0.27` with explicit `tls.Tls` and `std.sys.Random` capabilities, `bsqlite` SQLite `3.55.0` optimizations, and `-87` lines of `unwired_export` cleanup.

### Changed

- Upgraded Blood toolchain pin from `0.0.26` to `0.0.27` in `workspace.blood`, `package.lock`, `Dockerfile`, `.github/workflows/ci.yml`, and `.github/workflows/release.yml` (verified SHA-256).
- Added `source: .Blood` to root `Grant` entries in `workspace.blood` and added `.Random` capability to `sql.sqlite` / `bsqlite` in `workspace.blood` and `pkg/server/package.blood`.
- Migrated `arbo serve`, `arbo probe`, and `notify_smtp.blood` to Blood `0.0.27`'s explicit `tls.Tls` capability (root-scoped `tls.Unaudited`, fallible `tls.io.Handshake.client`) and threaded `std.sys.Random` through `backup.blood`, `checks_scheduler.blood`, and test suites.
- Resolved all 22 `unwired_export` lint findings (16 initial + 6 transitive) without loosening `blood-lint.json` by narrowing helpers to `priv fn`, deleting dead test-only wrappers, and extracting X.509 certificate tests into `pkg/server/src/checks_cert_tests.blood` (`154/154` tests passing; `blood lint` exits `0` with 2 `unused_needs` advice entries on `backup.blood:verify_integrity`).
- Static Linux musl binary is `7.42 MB` (`7,420,032 B`, `+17 KB` vs `v0.1.8`, build time improved from `107.3 s` to `93.3 s`), Docker image is `9.26 MB` (`9,264,162 B`), idle `Threads: 1` (`VmRSS: 9036 kB`). Under 500 HTTP monitors / 60 s, non-THP steady state measured `6.32–7.23 MiB` (`12.20–12.87 MiB` RSS, `RssAnon 6,480 kB`, `RssFile 6,392 kB`, `0.42–0.43%` CPU mean, WAL `27.5%` smaller in parallel compare: `2.56 MB` vs `3.53 MB`); runs hit by WSL2 `transparent_hugepage=[always]` 2 MiB collapses measured `11.29 MiB` median (`16.54 MiB` RSS, `0.706 s` start).
- Kept `ensure_pragmas()` because `anomalyco/blood#2657` and `#3982` remain open.

## [0.1.8] - 2026-12-29

Enables `http.Client.Reactor` HTTP keep-alive connection pooling for `arbo serve`, dropping 500-monitor median memory to `6.72 MiB` and CPU mean to `0.40%`.

### Changed

- Moved outbound HTTP client, DNS cache, TLS roots, and `std.tasks.PoolTasks` provisioning to `main.blood` (`serve` command) using `http.Client.Reactor` (`max_idle_per_host: 4`, `max_idle_total: 16`, `idle_pool_timeout_ms: 75_000`, `allow_http: true`, `allow_private_ips: true`).
- Added `SharedArboApp` in `pkg/server/src/app.blood` (backed by `std.sync.Shared<std.sync.Mutex<AppState>>`) so `std.tasks.PoolTasks` / `http.Client.Reactor` sees a `Portable + Shareable` layer handle while keeping `ArboApp` for existing tests; extracted shared `register_all_routes` and `handle_request` helpers used by both layers.
- Under the 500 HTTP monitors / 60 s Docker benchmark vs `v0.1.7`: `docker stats` median dropped from `7.03 MiB` to `6.72 MiB` (max `7.24` to `6.93 MiB`), CPU mean from `0.49%` to `0.40%`, CPU median from `0.54%` to `0.47%`, and start-to-first-`/healthz` median from `0.699 s` to `0.698 s` (`[0.696, 0.7, 0.7, 0.694, 0.698]`, `500` checks/min, `0` failed). Static binary grew from `7.17 MB` (`7,166,496 B`) to `7.40 MB` (`7,402,784 B`), Docker image (`inspect`) from `9.01 MB` (`9,010,626 B`) to `9.25 MB` (`9,246,914 B`), Docker unpacked (`export`) from `9.04 MB` to `9.28 MB` (`9,276,416 B`), and RSS median from `12.30 MiB` to `12.54 MiB` (max `12.66 MiB`). Idle threads stayed `1` (`VmSize: 17860 kB`, `VmRSS: 8804 kB`).

## [0.1.7] - 2026-12-29

Toolchain upgrade to Blood `0.0.26` (zero code changes needed), shrinking the static binary to `7.17 MB`, Docker image to `9.01 MB`, 500-monitor RSS median to `12.30 MiB`, and CPU mean to `0.49%`.

### Changed

- Upgraded Blood toolchain pin from `0.0.25` to `0.0.26` in `workspace.blood`, `package.lock`, `Dockerfile`, `.github/workflows/ci.yml`, and `.github/workflows/release.yml` (verified SHA-256).
- Brings upstream shared TLS receive buffer for outbound HTTPS (`anomalyco/blood#9915`), SQL bulk-query reuse (`#10071`), tighter enum calling convention (`#10026`), multi-service provide fix (`#10472`), and redacted `std.crypto` JSON/`Show`.
- Static Linux musl binary shrunk from `7.24 MB` to `7.17 MB` (`7,166,496 B`), Docker image from `9.08 MB` to `9.01 MB` (`9,010,626 B`), 500-monitor RSS median from `12.57 MiB` to `12.30 MiB` (max `12.41 MiB`), CPU mean from `0.51%` to `0.49%`, and start median to `0.699 s`.
- Kept `ensure_pragmas()` because `anomalyco/blood#2657` and `#3982` remain open.

## [0.1.6] - 2026-12-28

Adds a 60 s SipHash-keyed DNS cache for outbound checks and documents idle `/proc/1/smaps_rollup` measurements against Monita v1.4.1.

### Changed

- Enabled a 60 s SipHash-keyed DNS cache (`http.HostLookup.CachedWithKey(sip_key, 60_000_000_000u64)`) in `pkg/server/src/app.blood` (`serve()`), cutting 500-monitor CPU median from `0.67%` to `0.47%` (`0.62%` to `0.51%` mean), `docker stats` median from `7.07 MiB` to `6.93 MiB` (max `9.30` to `7.11 MiB`), and RSS max from `14.54` to `12.66 MiB` (`+35 KB` binary).

## [0.1.5] - 2026-12-28

Toolchain upgrade to Blood `0.0.25`, cutting static binary size by another 8.1% (`7.20 MB`), Docker image size to `9.04 MB`, and 500-monitor RSS median by 30.3% (`17.91 MiB` to `12.49 MiB`).

### Changed

- Upgraded Blood toolchain pin from `0.0.23` to `0.0.25` in `workspace.blood`, `package.lock`, `Dockerfile`, `.github/workflows/ci.yml`, and `.github/workflows/release.yml` (verified SHA-256).
- Fixed one `0.0.25` ownership checker finding (`view_escapes`) in `pkg/server/src/notify_store.blood` (`tg_set_bot_tx`) by calling `set_raw_tx` inside each match arm.
- Static Linux musl binary shrunk from `7.84 MB` to `7.20 MB` (`7,200,544 B`), Docker image from `9.34 MB` to `9.04 MB` (`9,044,674 B`, including pre-compressed `.gz` assets), idle RAM from `3.33 MiB` to `3.04 MiB`, and 500-monitor RSS median from `17.91 MiB` to `12.49 MiB` (`7.07 MiB` `docker stats` median, `0.62%` CPU mean, `0.693 s` start).
- Kept `ensure_pragmas()` because `anomalyco/blood#2657` and `#3982` remain open.

## [0.1.4] - 2026-12-25

Scheduler rhythm, pre-compressed gzip asset serving, and calmer status badge polish.

### Changed

- Scheduler `claim_tx` and `claim_for_location_tx` now advance `next_check_at` from the previous due time when less than half an interval behind, preventing interval drift on busy hosts (resets to `now + interval_s` when half an interval or more behind).
- Web builds emit gzip-only pre-compressed `.gz` assets (no `.br`), and `pkg/server/src/assets.blood` serves `.gz` files directly when present to avoid runtime re-compression.
- Normal states (`Up`, `Resolved`, `Fixed`) render as plain green text in `Tone.tsx` so exception pills (`Down`, `Issue`) stand out immediately.

## [0.1.3] - 2026-12-25

Toolchain upgrade to Blood `0.0.23` (including the upstream `anomalyco/blood#3975` fix returning Argon2id and scrypt scratch buffers immediately via `mmap`/`munmap` on Linux), shrinking the static binary by 16.3% and RSS under 500 active monitors by 10.8%.

### Changed

- Upgraded Blood toolchain pin from `0.0.22` to `0.0.23` in `workspace.blood`, `package.lock`, `Dockerfile`, `.github/workflows/ci.yml`, and `.github/workflows/release.yml` (verified SHA-256).
- Fixed two `0.0.23` ownership checker findings in `pkg/server/src/reports_postmortem.blood` and `pkg/server/src/reports_schedule.blood` by returning joined strings directly from match arms.
- Updated `scripts/benchmark/run.ts` to compare against `ghcr.io/pt-perkasa-pilar-utama/monita:1.4.1`.
- Static Linux musl binary shrunk from `9.37 MB` to `7.84 MB`, Docker image from `10.87 MB` to `9.34 MB`, idle RAM from `3.71 MiB` to `3.33 MiB`, and 500-monitor RSS median from `20.07 MiB` to `17.91 MiB` (`7.65 MiB` `docker stats` median, `0.696 s` start).
- Kept `ensure_pragmas()` (`cache_size = -1024`, `synchronous = FULL`, `foreign_keys = ON`) because `anomalyco/blood#2657` and `#3982` remain open.

## [0.1.2] - 2026-12-25

Operational hardening release adding automatic SQLite pragma restoration after writer replacement, production Docker Compose + Caddy deployment files, and updated GitHub Actions.

### Added

- `ensure_pragmas()` in `pkg/server/src/app.blood` restores `synchronous = FULL`, `foreign_keys = ON`, and `cache_size = -1024` after scheduler or daily database errors, guarding against `sql.sqlite` poisoned writer replacement (`anomalyco/blood#2657`, `#3982`).
- `docker-compose.yml` and `deploy/Caddyfile` for one-command production deployment behind Caddy HTTPS with a read-only root filesystem and dropped Linux capabilities.

### Changed

- Upgraded GitHub Actions in `.github/workflows/ci.yml` and `.github/workflows/release.yml` (`actions/checkout@v7`, `actions/upload-artifact@v7`, `docker/login-action@v4`, `docker/build-push-action@v7`).

## [0.1.1] - 2026-12-24

Performance and footprint release cutting Docker image size by 24% and median RAM under 500 active monitors by 73.7% compared to the initial dynamic glibc build.

### Changed

- Switched Linux container and release binary builds (`Dockerfile`, `.github/workflows/release.yml`) to statically linked `x86_64-unknown-linux-musl` with `--opt z --lto full` (binary `9.37 MB`, Docker image `10.87 MB`, zero shared libraries).
- Set `BLOOD_RT_NOCACHE=1` in `Dockerfile` and `deploy/arbo.service` so allocations go straight to musl `mallocng`, eliminating the redundant Blood free cache.
- Set `PRAGMA cache_size = -1024` (1 MiB) in `init_database()` (`pkg/server/src/app.blood`) instead of `bsqlite`'s default `-8192` KiB (8 MiB).
- Median RAM under 500 active monitors improved from `29.26 MiB` (initial glibc) / `11.73 MiB` (glibc tuned) to `7.70 MiB` (`20.07 MiB` RSS); startup median improved to `0.695 s`.

## [0.1.0] - 2026-12-24

Initial release of ARBO (`arbo-monitor`), a single-binary, single-SQLite-file rewrite of [Monita v1.3.0](https://github.com/PT-Perkasa-Pilar-Utama/monita) in Blood `0.0.22`.

### Added

- Pure zero-capability domain cores in `pkg/core` (`caps: []`, runtime `deps: []`): fair-share scheduler picker, incident and maintenance state machines, RFC 6238 TOTP, ISO/IEC 18004 Level M QR SVG generator, PDF 1.4 writer (`/Producer (ARBO)`), AWS S3 SigV4 signer, rate limiter, and `pkg/verify` proofs.
- Squashed SQLite schema in `migrations/0001_init.sql` (40 tables, 26 indexes, 2 slot triggers).
- Accounts, sessions (`arbo_session`), single-use invites, TOTP 2FA with recovery codes, Argon2id password hashing (`m=19456,t=2,p=1`), RBAC (`super_admin`, `tl`, `supervisor`), and scoped `ak_` project API keys with CIDR IP allowlists.
- HTTP, TCP, DNS, and ICMP monitors, cron heartbeats (`/ping/{token}` and `/fail`), 15-minute slot rollups, 24-hour sparklines, 90-day daily summaries, and a zero-query-idle fair-share scheduler with micro-batch commits (up to 16 results per write transaction).
- Maintenance windows, incident lifecycle, manual incidents, post-mortems, and reclassification (`planned`, `false_alarm`).
- Notification outbox with 120 s claim lease, 1m/5m/15m backoff, `SlowServers` cooldown, pure Blood SMTP client (plain, STARTTLS, TLS 1.3, AUTH PLAIN/LOGIN, MIME PDF attachments), webhook formatters (`json`, `discord`, `telegram`, `telegram_bot`, `ntfy`, `pagerduty`), and Telegram bot linking.
- Public status pages (`EN` / `ID`), 3-month uptime calendar, CORS JSON API, changelog, and bug ticket board with SEC-14 Triage double-filter, RFC 7578 multipart gating (SEC-19), `pkg/image` metadata stripping (SEC-35), and local or S3 SigV4 image storage.
- Remote probe locations (`al_` tokens, multi-location quorum) and `arbo probe` CLI command.
- A4 summary and incident PDF reports, scheduled weekly/monthly emails, WAL `TRUNCATE` streaming backups with `PRAGMA integrity_check` and retention pruning, systemd units (`deploy/arbo.service`, `deploy/arbo-probe.service`), and full `arbo` CLI.
- Rebranded React 19 SPA (`web/` + `static/`), 3-stage `scratch` Docker image, GitHub Actions CI, benchmark script (`scripts/benchmark/run.ts`), MIT license, and README with live screenshots.
- Default glibc memory tuning (`MALLOC_MMAP_THRESHOLD_=131072`, `MALLOC_TRIM_THRESHOLD_=131072`) in `Dockerfile` and `deploy/arbo.service` so freed 19 MiB Argon2id buffers return to the OS immediately on Linux.

### Known limits

- Blood `0.0.22` marks `std.crypto` and `pkg/tls` as pre-alpha and unaudited; deploy ARBO behind Caddy or nginx for inbound HTTPS.
- `pkg/http` client currently dials IPv4 only and speaks TLS 1.3 only without `skip_tls_verify`.
- `pkg/http` `serve_on_signals` invokes scheduler ticks and `/api/v1/probe/work` inline on the single-threaded reactor (idle ticks execute zero queries).
- The `scratch` container image omits the system `ping` binary, so ICMP checks return a clear refusal message inside Docker.
