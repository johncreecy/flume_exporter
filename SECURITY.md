# Security policy

## Supported versions

Only the latest release is supported. Fixes land on `main` and ship in the next release.

## Reporting a vulnerability

Please do not open a public issue for a security problem.

Report it privately with GitHub's
[private vulnerability reporting](../../security/advisories/new)
(the **Security** tab, then **Report a vulnerability**).

This is a hobby project maintained in spare time. I aim to reply within a week.

## Scope notes

- The exporter has no authentication or TLS of its own. Keep its port on a trusted network,
  or put it behind a reverse proxy or firewall.
- Never include credentials, tokens or device IDs in a report. Redact them first.
