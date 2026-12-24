# Product

ARBO (`arbo-monitor`) is a self-hosted uptime monitoring, cron heartbeat, incident tracking, public status page, bug ticket, and PDF reporting platform written as a single binary backed by a single SQLite file.

It is a Blood `0.0.22` rewrite of [Monita v1.3.0](https://github.com/PT-Perkasa-Pilar-Utama/monita), keeping the React 19 UI and operational workflows while isolating I/O behind Blood services and layers, verifying core state machines with `pkg/verify`, and optimizing check throughput with zero-query idle ticks and micro-batch commits.

## Who it is for

Small engineering teams and self-hosters who want one lightweight, easy-to-back-up process covering:

- Uptime monitoring across HTTP, TCP, DNS, and ICMP endpoints.
- Dead-man-switch cron heartbeat monitoring via `/ping/{token}` and `/fail`.
- Incident lifecycles, maintenance windows, and post-mortem reports.
- Public bilingual (`EN` / `ID`) status pages and release changelogs.
- Incoming bug tickets with lossless image sanitization and local or S3-compatible storage.
- Multi-location remote probes (`arbo probe`) with quorum verdicts.

## Design goals

- **Single binary, single database:** One executable and one SQLite file make installation, upgrades, and WAL `TRUNCATE` backups simple.
- **Explicit capability boundaries:** Pure domain logic lives in `pkg/core` with `caps: []` and zero runtime dependencies; side effects stay in `pkg/server`.
- **Lean footprint:** Static `scratch` Docker image (~14.34 MB), ~0.70 s startup, and 11.73 MiB median active RAM under 500 HTTP monitors with the shipped glibc tuning.
- **Honest security boundaries:** Argon2id password hashing, TOTP 2FA, RBAC (`super_admin`, `tl`, `supervisor`), scoped `ak_` API keys with CIDR allowlists, SEC-14/19/22/30/31/35 guards, and explicit documentation of Blood `0.0.22` pre-alpha limits.

## Non-goals (v0.1.0)

- Replacing enterprise distributed metrics systems (Prometheus, OpenTelemetry pipelines).
- Built-in public TLS termination (run ARBO behind Caddy or nginx in production).
- Multi-database horizontal sharding or external message brokers.
