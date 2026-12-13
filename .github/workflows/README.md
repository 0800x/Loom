# GitHub Actions map

The workflows are grouped by purpose. Pull requests use read-only validation;
release publication is manual or tied to an approved release ref.

## Pull-request and push validation

- `flutter-ci.yml` — Dart/Flutter package analysis and tests, plus native MLS
  integration.
- `chat-ux-review.yml` — focused UX regressions and actionable Flutter failure
  summaries.
- `node-ci.yml` — Home Node server tests.
- `node-manager-ci.yml` — Go manager tests, installer and production-fixture
  checks, and cross-platform manager builds.
- `session-security-ci.yml` — session/DTN contracts and Rust/Dart provider
  checks.
- `security-hygiene.yml` and `security-completion.yml` — repository security,
  dependency, secret, and release-surface checks.

## Build and release operations

- `loom-alpha.yml` — canonical validation and client, Node Manager, Node image,
  and candidate builds. Use `all-clients` for a build-only run across clients
  and Node outputs; use `full-release` only for an approved release operation.
- `flutter-desktop-ci.yml` — manually dispatched iOS simulator and standalone
  Node UI engineering builds.
- `product-captures.yml` — manually generated product screenshots.
- `publish-composed-0.6.yml` and `publish-saved-build.yml` — controlled,
  manual publication from already verified build artifacts.

## Maintenance policy

Keep one-off branch repair, history rewrite, and self-dispatch workflows out of
this directory. CI must not format, commit, push, or force-push changes back to a
contributor's branch. Formatting and validation failures should be fixed in the
source branch and reported by the regular validation workflows.
