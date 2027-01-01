<p align="center">
  <img src="assets/arbo-logo.png" alt="ARBO TEAM logo" width="140" />
</p>

<h1 align="center">ARBO</h1>

<p align="center">
  Self-hosted uptime monitoring, cron heartbeats, incident management, public status pages, bug tickets, and PDF reports built in <a href="https://github.com/anomalyco/blood">Blood</a>.
</p>

<p align="center">
  <a href="https://github.com/ARBO-TEAM/arbo-monitor/actions/workflows/ci.yml"><img src="https://github.com/ARBO-TEAM/arbo-monitor/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <img src="https://img.shields.io/badge/Blood-0.0.30-16171a" alt="Blood 0.0.30" />
  <img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="MIT License" />
</p>

ARBO (`arbo-monitor`) is a single-binary, single-SQLite-file rewrite of [Monita v1.3.0](https://github.com/PT-Perkasa-Pilar-Utama/monita) in Blood `0.0.30`. It keeps the full API and React 19 UI experience rebranded for ARBO while isolating I/O behind Blood services and layers, proving critical state machines with `pkg/verify`, and optimizing scheduler throughput with zero-query idle ticks and micro-batch check commits.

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

## Benchmark: ARBO v0.1.11 vs Monita v1.4.1

Both tools ran on the same machine under Docker `linux/x86_64`, checking **500 HTTP endpoints every 60 seconds** against `nginx:1.29-alpine` (`--warm 60 --measure 120`, 11 samples, 5 container restarts). Check counts come from nginx's own access log. Reproduce with:

```sh
bun scripts/benchmark/run.ts --only arbo,monita --warm 60 --measure 120
```

| Metric | ARBO v0.1.11 (Blood `0.0.30`, tuned cache + `Client.Reactor` + explicit `tls.Tls`) | Monita v1.4.1 (Rust) |
| --- | ---: | ---: |
| Linux x86-64 release binary | **6.69 MB** (`6,693,120 B`, static) | 9.38 MB (published) |
| Docker image size (`inspect`) | **8.54 MB** (`8,537,250 B`) | 9.61 MB (`9,611,442 B`) |
| Docker unpacked (`export`) | **8.57 MB** (`8,566,784 B`) | 9.63 MB (`9,630,208 B`) |
| Start to first `/healthz` (median of 5) | 0.699 s | **0.697 s** |
| Checks completed per minute (of 500) | 500 (0 failed) | 500 (0 failed) |
| CPU mean (% of 1 core) | 0.48% (median 0.45%) | **0.32%** (median 0.39%) |
| Memory median (`docker stats`) | 6.32 MiB (max 7.62 MiB) | **5.18 MiB** (max 5.75 MiB) |
| Resident memory (`top` RSS) | 10.83 MiB (max 10.87 MiB) | **9.33 MiB** (max 9.46 MiB) |

Idle container snapshot (`/proc/1/status`, 0 monitors): ARBO `v0.1.10` uses **`7,896 kB` `VmRSS`** (`RssAnon: 2,660 kB`, `RssFile: 5,236 kB`, `VmSize: 17,136 kB`, `1` thread), `724 kB` (`8.4%`) lower than Monita `v1.4.1`'s `8,620 kB` idle RSS (`11` threads, `VmSize: 32,312 kB`).

Optimization progression for ARBO under the same 500-monitor workload:

- Initial dynamic glibc build (Blood `0.0.22`): `29.26 MiB` median (`39.36 MiB` RSS), `14.34 MB` image
- glibc with `MALLOC_MMAP_THRESHOLD_=131072` and `MALLOC_TRIM_THRESHOLD_=131072`: `11.73 MiB` median (`22.02 MiB` RSS), `14.34 MB` image
- Static musl (`--opt z`), `BLOOD_RT_NOCACHE=1`, `PRAGMA cache_size = -1024` (Blood `0.0.22`): `7.70 MiB` median (`20.07 MiB` RSS), `10.87 MB` image
- Blood `0.0.23` (includes `anomalyco/blood#3975` Argon2id `mmap`/`munmap` fix): `7.65 MiB` median (`17.91 MiB` RSS), `9.34 MB` image (`7.84 MB` static binary)
- Blood `0.0.25` (`v0.1.5`, interval drift catch-up and pre-gzipped assets): `7.07 MiB` median (`12.49 MiB` RSS, `0.62%` CPU mean), `9.04 MB` image (`7.20 MB` static binary)
- Blood `0.0.25` + 60 s SipHash DNS cache (`v0.1.6`): `6.93 MiB` median (`12.57 MiB` RSS, `0.51%` CPU mean), `9.08 MB` image (`7.24 MB` static binary)
- Blood `0.0.26` (`v0.1.7`, shared TLS receive buffer and SQL/codegen improvements): `7.03 MiB` median (max `7.24 MiB`), `12.30 MiB` RSS (max `12.41 MiB`), `0.49%` CPU mean, `9.01 MB` image (`7.17 MB` static binary)
- Blood `0.0.26` + `http.Client.Reactor` keep-alive pool (`v0.1.8`): `6.72 MiB` median (max `6.93 MiB`), `12.54 MiB` RSS (max `12.66 MiB`), `0.40%` CPU mean, `9.25 MB` image (`7.40 MB` static binary)
- Blood `0.0.27` (`v0.1.9`, explicit `tls.Tls` / `std.sys.Random`, `bsqlite` SQLite `3.55.0` optimizations, `-87` lines `unwired_export` cleanup): `6.32–7.23 MiB` non-THP steady state (`12.20–12.87 MiB` RSS, `0.42–0.43%` CPU mean), `9.26 MB` image (`7.42 MB` static binary); `11.29 MiB` / `16.54 MiB` RSS when WSL2 THP `always` collapses 2 MiB huge pages
- Blood `0.0.30` (`v0.1.10`, LLVM `-Oz` string/SSO sharing, cold `optsize`, zero-copy first HTTP chunk, WAL refresh in place, AWS-LC ready): `6.79 MiB` median (max `7.01 MiB`), `12.05 MiB` RSS (max `12.15 MiB`), `0.42%` CPU mean, `7,896 kB` idle RSS, `8.54 MB` image (`6.69 MB` static binary)
- Blood `0.0.30` + active memory tuning (`v0.1.11`, `cache_size = -256`, `stmt_cache: 16`, `read_chunk_bytes: 4096`, `max_idle_per_host: 2`, `max_idle_total: 4`): **`6.32 MiB` median (max `7.62 MiB`), `10.83 MiB` RSS (max `10.87 MiB`), `0.45%` CPU median (`0.48%` mean), `8.54 MB` image (`6.69 MB` static binary)**

### Idle footprint (`/proc/1/smaps_rollup`)

Freshly started container with zero monitors (measured from `/proc/1/smaps_rollup` and `/proc/1/status` on Linux `x86_64`):

| Metric | ARBO v0.1.6 (Blood `0.0.25`) | Monita v1.4.1 (Rust) |
| --- | ---: | ---: |
| Total RSS (`smaps_rollup`) | 8,740 kB | **8,620 kB** |
| Anonymous (`Pss_Anon`) | 2,832 kB | **2,524 kB** |
| Main stack (`[stack]`) | 372 kB | **44 kB** |
| Non-stack anon (`Pss_Anon - stack`) | **2,460 kB** | 2,480 kB |
| File pages (`Pss_File`) | **5,900 kB** | 6,092 kB |
| Virtual memory (`VmSize`) | **17,748 kB** | 32,312 kB |
| OS threads | **1** | 11 |

A minimal Blood `0.0.25` musl binary (`233 KB`) uses `264 kB` RSS (`20 kB` anon, `4 kB` stack). In `v0.1.8`, enabling `http.Client.Reactor` keep-alive pooling dropped active 500-monitor median memory from `7.03 MiB` to `6.72 MiB` (max `6.93 MiB`) and CPU mean from `0.49%` to `0.40%` (idle threads remain `1`, `VmSize: 17860 kB`, `VmRSS: 8804 kB`); the remaining gap vs Monita `v1.4.1` (`6.72 MiB` vs `5.18 MiB`) comes from active working-set allocations (not Blood's idle runtime baseline).

### Scheduler micro-benchmark

In-process deterministic test (`sql.sqlite.Memory`, `Prober.Stub`, 500 monitors across multiple projects):

- Idle tick queries: `0` (atomic `next_monitor_at` / `next_heartbeat_at` / `next_outbox_at` caches)
- Claimed and committed: `500` monitors in `33` write transactions (`1` claim tx + `32` micro-batch commit txs of up to 16 results)
- Total elapsed time: `171 ms`

### Honest notes on current limits

- Memory usage under 500 active monitors is `6.32 MiB` median (max `7.62 MiB`, `10.83 MiB` RSS) vs Monita `v1.4.1`'s `5.18 MiB` (`9.33 MiB` RSS). From the initial dynamic glibc build, median RAM dropped 78.4% (`29.26 MiB` to `6.32 MiB`) and RSS dropped 72.5% (`39.36 MiB` to `10.83 MiB`). The static binary is 28.6% smaller than Monita `v1.4.1` (`6.69 MB` vs `9.38 MB`), the Docker image is 11.2% smaller (`8.54 MB` vs `9.61 MB`), and idle RSS is lower (`7,896 kB` vs `8,620 kB`).
- Blood `0.0.30` README marks `std.crypto` and `pkg/tls` as pre-alpha and unaudited. Put ARBO behind Caddy or nginx for inbound HTTPS.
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

For production, set `ARBO_ENV=prod` and an `https://` `ARBO_BASE_URL` behind Caddy or nginx, or use the included Compose stack:

```sh
ARBO_DOMAIN=status.example.com docker compose up -d
docker compose run --rm -T arbo admin create --email admin@example.com
```

### Build from source

Requirements: Blood `0.0.30`, Clang 16+ / `lld`, and Bun (for `web/dist`).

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
- `deploy/` — `arbo.service`, `arbo-probe.service`, and `Caddyfile`
- `docker-compose.yml` — production stack with read-only rootfs and Caddy HTTPS proxy
- `scripts/benchmark/run.ts` — Docker benchmark runner comparing ARBO and Monita
- `.github/workflows/ci.yml` & `release.yml` — CI checks/tests/Docker smoke test and tagged releases with GHCR publishing
- `CHANGELOG.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `GOVERNANCE.md`, `PRODUCT.md`, `ROADMAP.md`, `SECURITY.md` — project and community docs
- `assets/` — ARBO TEAM logo and live UI screenshots

## License

MIT — see [LICENSE](LICENSE). Rewritten from [Monita](https://github.com/PT-Perkasa-Pilar-Utama/monita) (MIT License).
