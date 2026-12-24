<p align="center">
  <img src="assets/arbo-logo.png" alt="ARBO TEAM logo" width="140" />
</p>

<h1 align="center">ARBO</h1>

<p align="center">
  Self-hosted uptime monitoring, cron heartbeats, incident management, public status pages, bug tickets, and PDF reports built in <a href="https://github.com/anomalyco/blood">Blood</a>.
</p>

<p align="center">
  <a href="https://github.com/ARBO-TEAM/arbo-monitor/actions/workflows/ci.yml"><img src="https://github.com/ARBO-TEAM/arbo-monitor/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <img src="https://img.shields.io/badge/Blood-0.0.22-16171a" alt="Blood 0.0.22" />
  <img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="MIT License" />
</p>

ARBO (`arbo-monitor`) is a single-binary, single-SQLite-file rewrite of [Monita v1.3.0](https://github.com/PT-Perkasa-Pilar-Utama/monita) in Blood `0.0.22`. It keeps the full API and React 19 UI experience rebranded for ARBO while isolating I/O behind Blood services and layers, proving critical state machines with `pkg/verify`, and optimizing scheduler throughput with zero-query idle ticks and micro-batch check commits.

## Screenshots

| Sign in | Projects |
| :---: | :---: |
| ![ARBO login screen](assets/screenshots/01-login.png) | ![ARBO projects overview](assets/screenshots/02-projects.png) |

| Project Overview | Monitor Detail |
| :---: | :---: |
| ![ARBO project overview](assets/screenshots/03-project-overview.png) | ![ARBO monitor detail](assets/screenshots/04-monitor-detail.png) |

| Public Status (Light) | Public Status (Dark) |
| :---: | :---: |
| ![ARBO public status page light theme](assets/screenshots/05-public-status.png) | ![ARBO public status page dark theme](assets/screenshots/06-public-status-dark.png) |

## Benchmark: ARBO v0.1.0 vs Monita v1.3.0

Both tools ran sequentially on the same machine under Docker `27.3.1 linux/x86_64`, checking **500 HTTP endpoints every 60 seconds** against `nginx:1.29-alpine` (`--warm 60 --measure 120`, 11 samples, 5 container restarts). Check counts come from nginx's own access log. Reproduce with:

```sh
bun scripts/benchmark/run.ts --only arbo,monita --warm 60 --measure 120
```

| Metric | ARBO v0.1.0 (Blood `0.0.22`) | Monita v1.3.0 (Rust) |
| --- | ---: | ---: |
| Linux x86-64 release binary | **9.70 MB** (`9,696,744 B`) | 13.88 MB (published) |
| Docker image size (`inspect`) | **14.34 MB** (`14,340,224 B`) | 16.01 MB (`16,009,317 B`) |
| Docker unpacked (`export`) | **14.37 MB** (`14,373,376 B`) | 17.02 MB (`17,024,000 B`) |
| Start to first `/healthz` (median of 5) | **0.699 s** | 0.702 s |
| Checks completed per minute (of 500) | 500 (0 failed) | 500 (0 failed) |
| CPU mean (% of 1 core) | 0.51% (median 0.59%) | **0.29%** (median 0.32%) |
| Memory median (`docker stats`) | 29.26 MiB (max 29.35 MiB) | **5.58 MiB** (max 5.89 MiB) |
| Resident memory (`top` RSS) | 39.36 MiB | **11.86 MiB** |

### Scheduler micro-benchmark

In-process deterministic test (`sql.sqlite.Memory`, `Prober.Stub`, 500 monitors across multiple projects):

- Idle tick queries: `0` (atomic `next_monitor_at` / `next_heartbeat_at` / `next_outbox_at` caches)
- Claimed and committed: `500` monitors in `33` write transactions (`1` claim tx + `32` micro-batch commit txs of up to 16 results)
- Total elapsed time: `171 ms`

### Honest notes on current limits

- Memory usage is higher than Monita in the pre-override Docker benchmark (`29.26 MiB` vs `5.58 MiB`). Profiling showed the idle container before login uses `7.33 MiB` (`RssAnon 7,072 kB`), and one login jumps by `+19.00 MiB` (`RssAnon 26,524 kB`). Blood `0.0.22`'s Linux runtime (`std/rt/buf.blood`) calls glibc `mallopt` to lock `M_MMAP_THRESHOLD` at `32 MiB + 64 KiB` and `M_TRIM_THRESHOLD` at `64 MiB + 128 KiB`, keeping the freed 19 MiB Argon2id matrix on the `brk` heap. `Dockerfile` and `deploy/arbo.service` now set `MALLOC_MMAP_THRESHOLD_=131072` and `MALLOC_TRIM_THRESHOLD_=131072`, bypassing that override and dropping RAM across 500 active monitors in the 4-stage audit from `29.13 MiB` to `11.25 MiB` (`7.10 MiB` right after login). The table above reflects the earlier full benchmark before those env vars were added. The remaining gap (`11.25 MiB` vs `5.58 MiB`) reflects baseline runtime overhead plus `bsqlite`'s default `PRAGMA cache_size = -8192` KiB (8 MiB, 4x SQLite's standard 2 MiB); `PRAGMA cache_size = -2000` has not been benchmarked yet.
- Blood `0.0.22` README marks `std.crypto` and `pkg/tls` as pre-alpha and unaudited. Put ARBO behind Caddy or nginx for inbound HTTPS.
- `pkg/http` client currently dials IPv4 only and speaks TLS 1.3 only without `skip_tls_verify`. `Prober` is isolated behind a Blood service so an audited TLS 1.2 / IPv6 adapter can plug in without changing domain code.
- `pkg/http` `serve_on_signals` executes scheduler ticks and `/api/v1/probe/work` inline on the single-threaded reactor. Idle ticks are non-blocking and query-free.
- The `scratch` container image omits the system `ping` binary, so HTTP/TCP/DNS checks run while ICMP `ping` checks return a clear refusal message.

## Features

- **Checks and heartbeats**: HTTP (GET/HEAD/POST/PUT, headers, body, auth from sealed secrets, keyword match, redirect guard), TCP, DNS, ICMP ping, cron heartbeats (`/ping/{token}` and `/fail` with 1 KiB UTF-8-safe cause truncation), 15-minute `check_slots` / `ping_slots` rollups, 24h sparklines, and 90-day daily summaries.
- **Incidents and maintenance**: Pure state machine verified with `pkg/verify`, manual incidents, status updates, hand resolve with heartbeat rearm, `planned` / `false_alarm` reclassification, and maintenance windows with suppression and held heartbeat failures.
- **Notifications**: Outbox worker with 120 s claim lease, 1m/5m/15m backoff, `SlowServers` head-of-line cooldown, 5 default owner email cards, pure Blood SMTP client (plain, STARTTLS, implicit TLS 1.3, AUTH PLAIN/LOGIN, MIME PDF attachments), webhook formatters (`json`, `discord`, `telegram`, `telegram_bot`, `ntfy`, `pagerduty`), and Telegram bot linking.
- **Accounts and RBAC**: Argon2id PHC (`m=19456,t=2,p=1`), `arbo_session` cookies, single-use invites, RFC 6238 TOTP 2FA with pure Blood QR SVG and recovery codes, `super_admin` / `tl` / `supervisor` roles, scoped `ak_` project API keys with CIDR IP allowlists, and SEC-22 redaction.
- **Status pages, changelog, and tickets**: Public status pages (`EN`/`ID`), 3-month uptime calendar, CORS `/api/v1/public/status/{slug}`, release notes changelog, bug ticket board with SEC-14 Triage double-filter, RFC 7578 multipart gate (SEC-19), `pkg/image` metadata stripping (SEC-35), local or S3 SigV4 image storage, daily digests, and orphan sweeps.
- **Remote probe locations and PDF reports**: `al_` probe locations with multi-location quorum (`verdict.judge`), `arbo probe` CLI, A4 summary and incident PDFs (`/Producer (ARBO)` without monitor URLs), weekly/monthly scheduled PDF emails, and post-mortem workflow.

## Quick start

### Docker

```sh
docker build -t arbo:local .

docker run --rm -i -v arbo-data:/data \
  -e ARBO_ENV=dev \
  -e ARBO_DB_PATH=/data/arbo.db \
  arbo:local admin create --email admin@example.com

docker run -d --name arbo \
  -p 7466:7466 \
  -v arbo-data:/data \
  -e ARBO_ENV=dev \
  -e ARBO_BIND=0.0.0.0:7466 \
  -e ARBO_BASE_URL=http://localhost:7466 \
  -e ARBO_DB_PATH=/data/arbo.db \
  arbo:local
```

For production, set `ARBO_ENV=prod` and an `https://` `ARBO_BASE_URL` behind Caddy or nginx.

### Build from source

Requirements: Blood `0.0.22`, Clang 16+ / `lld`, and Bun (for `web/dist`).

```sh
# Frontend
cd web && bun install --frozen-lockfile && bun run build && cd ..

# Backend checks, lint, tests, and release build
blood check
blood lint pkg/core pkg/server
blood test
blood build arbo.server.main -o target/arbo --release --opt s --lto full
```

### CLI

```text
arbo [--env-file PATH] serve
arbo [--env-file PATH] migrate
arbo [--env-file PATH] setup [--yes]
arbo [--env-file PATH] service <install|uninstall|status|logs [-f]>
arbo [--env-file PATH] whereis [env|data|backups|bin|service|logs]
arbo [--env-file PATH] admin create --email <email>
arbo [--env-file PATH] admin reset-password --email <email>
arbo [--env-file PATH] admin reset-sign-in --email <email>
arbo probe install [--server URL] [--token TOKEN]
arbo probe uninstall
arbo probe [--server URL] [--token TOKEN] [--concurrency N]
arbo --version
```

Configuration reads `ARBO_*` environment variables with fallback to `MONITA_*` when unset or blank.

## Verification

- `blood check`: `ok: check`
- `blood lint pkg/core pkg/server`: `ok: 0 lint findings`
- `blood test` (native): `151/151` passed (`0` failed, `0` skipped, `0` refused)
- `pkg/verify`: `incidents.step` (`fto=1/2/3`) `Proved`, `maintenance.state` `Proved`, `verdict_stale_quorum` `Sampled` (`256`), `totp_no_replay` `Sampled` (`32`)
- `web` (`bun test` and `bun run type-check`): `149/149` passed, `0` type errors in `285` files
- Live Playwright check across login, projects, overview, monitor detail, and light/dark status pages: `0` page errors, `0` unexpected HTTP `>= 400` responses

## Repository layout

- `pkg/core/` — pure zero-capability domain cores (`caps: []`, runtime `deps: []`)
- `pkg/server/` — modular monolith HTTP server, SQLite store, scheduler, SMTP, image pipeline, and CLI
- `migrations/0001_init.sql` — squashed 40-table SQLite schema (26 indexes, 2 slot triggers)
- `web/` & `static/` — React 19 SPA and static assets
- `deploy/` — `arbo.service` and `arbo-probe.service` systemd units
- `scripts/benchmark/run.ts` — Docker benchmark runner comparing ARBO and Monita
- `.github/workflows/ci.yml` & `release.yml` — CI checks/tests/Docker smoke test and tagged releases with GHCR publishing
- `CHANGELOG.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `GOVERNANCE.md`, `PRODUCT.md`, `ROADMAP.md`, `SECURITY.md` — project and community docs
- `assets/` — ARBO TEAM logo and live UI screenshots

## License

MIT — see [LICENSE](LICENSE). Rewritten from [Monita](https://github.com/PT-Perkasa-Pilar-Utama/monita) (MIT License).
