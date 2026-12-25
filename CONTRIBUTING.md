# Contributing to ARBO

Thank you for contributing to ARBO. This guide covers local setup, required checks, pull requests, and releases.

## Before you start

- For a bug, feature request, or question, search existing issues first and open a new one before starting large work.
- For a security vulnerability, do not open a public issue. Follow [SECURITY.md](SECURITY.md).
- Participation follows the [Code of Conduct](CODE_OF_CONDUCT.md).

## Requirements

| Tool | Version | Note |
| --- | --- | --- |
| Blood | `0.0.23` | Pinned in `Dockerfile` and `.github/workflows/ci.yml` |
| Clang / lld | 16+ | Needed for native linking (`BLOOD_CC` if multiple versions are installed) |
| Bun | 1.x | Builds `web/dist` and runs frontend tests and type-checking |
| Docker | Optional | Builds and smoke-tests the `scratch` container image |

## Local setup

```sh
git clone https://github.com/ARBO-TEAM/arbo-monitor.git
cd arbo-monitor

# Frontend dependencies and build
cd web && bun install --frozen-lockfile && bun run build && cd ..

# Fetch locked Blood dependencies
blood pkg fetch

# Run locally in dev mode
ARBO_ENV=dev ARBO_BIND=127.0.0.1:7466 ARBO_BASE_URL=http://127.0.0.1:7466 \
  ARBO_DB_PATH=/tmp/arbo.db ARBO_STATIC_DIR=. blood run arbo.server.main -- serve
```

## Making changes

- Keep pure domain logic in `pkg/core` with zero capabilities (`caps: []`) and no runtime dependencies.
- Keep I/O, SQL, HTTP, SMTP, and storage adapters isolated inside `pkg/server`.
- Do not weaken `blood-lint.json` (`{"lexicon": true}`).
- Keep one logical change per pull request, with tests covering new behaviour or bug fixes.
- Update [CHANGELOG.md](CHANGELOG.md) under `## [Unreleased]` for user-visible changes.
- Do not edit `migrations/0001_init.sql` after release; add a new numbered migration for schema changes.

Commit messages follow Conventional Commits (`type(scope): subject`), for example `fix(checks): clamp fail cause length to 1 KiB`.

## Required checks

```sh
# Backend
blood check
blood lint pkg/core pkg/server
blood test
blood build arbo.server.main -o target/arbo --release --opt s --lto full

# Frontend
cd web && bun run type-check && bun test && bun run build && cd ..
```

CI runs the same checks plus a Docker build and `/healthz` smoke test in [ci.yml](.github/workflows/ci.yml).

## Opening a pull request

1. Branch from `main`, for example `fix/cache-size`.
2. Run all required checks locally.
3. Open a pull request and complete the template.
4. Ensure CI passes and wait for maintainer review.

## Cutting a release

1. Move `## [Unreleased]` entries in [CHANGELOG.md](CHANGELOG.md) under a new version heading with the release date.
2. Commit as `chore: release vX.Y.Z` and create an annotated tag `git tag -a vX.Y.Z -m vX.Y.Z`.
3. Push `main` and the tag. `.github/workflows/release.yml` builds the Linux binary, verifies `--version`, builds and pushes the container image to GHCR, and publishes the release archive and SHA-256 checksums.
