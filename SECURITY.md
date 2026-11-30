# Security Policy

## Supported Versions

Only the latest release is supported. When in doubt, check the [latest release](https://github.com/auguruk/authentik-agent/releases/latest), and run `apk update && apk upgrade` to get the current packages from the [apk repository](https://auguruk.github.io/authentik-agent/).

Published packages are built from the `main` branch. Security issues in changes on `main` that have not been released yet can be reported as well, but we may not issue security advisories for issues that never reached a release.

| Version          | Supported          |
| ---------------- | ------------------ |
| `main`           | :white_check_mark: |
| latest release   | :white_check_mark: |
| < latest release | :x:                |

## Reporting a Vulnerability

Severe security issues can be reported using https://github.com/auguruk/authentik-agent/security/advisories/new. Please do not report them in a public issue.

For minor security issues, [create an issue](https://github.com/auguruk/authentik-agent/issues/new) in the auguruk/authentik-agent repository.

This repository packages the upstream [goauthentik/platform](https://github.com/goauthentik/platform) agent for Alpine Linux. If a severe issue is in the upstream code and is not specific to these packages, please report it [privately to upstream](https://github.com/goauthentik/platform/security/advisories/new).
