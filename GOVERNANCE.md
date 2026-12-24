# Governance

This document defines how ARBO is maintained, who holds repository permissions, and how decisions are made.

## Maintainers

ARBO is maintained by [ARBO-TEAM](https://github.com/ARBO-TEAM).

| Role | GitHub | Responsibilities |
| --- | --- | --- |
| Lead maintainer | [@wafik](https://github.com/wafik) | Architecture, releases, security response, final review, repository settings |

## Roles and permissions

| Role | Access | Granted to |
| --- | --- | --- |
| Contributor | Fork and open pull requests | Anyone |
| Triager | Label and organize issues | Trusted contributors invited by a maintainer |
| Maintainer | Review and merge pull requests, cut releases | By decision of the lead maintainer |

Repository settings, release tags, and container registry publishing are restricted to maintainers.

## Becoming a maintainer

Merge access is earned through sustained, high-quality contributions: merged pull requests, constructive code reviews, and adherence to [CONTRIBUTING.md](CONTRIBUTING.md). Updates to the maintainer list are made through pull requests against this file so the record stays transparent.

## Decision making

Routine changes follow the pull-request process in [CONTRIBUTING.md](CONTRIBUTING.md). Design tradeoffs and disagreements are discussed directly in the relevant issue or pull request. The lead maintainer has final say on scope, schema changes, security posture, and release timing.

## Updating this document

Open a pull request modifying this file; approval from the lead maintainer is required before merging.
