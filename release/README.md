# Loom 0.7.8 — Beta

Loom 0.7.8 is the current repository beta snapshot. Public preview artifacts
are published only after the required GitHub Actions validation and build jobs
succeed. Check [GitHub Releases](https://github.com/0800x/Loom/releases) for
the exact commit and available downloads, and [Actions](https://github.com/0800x/Loom/actions/workflows/android.yml)
for build status.

| Component | Version |
| --- | --- |
| Messenger | 0.7.8+65 |
| Node runtime | 0.10.22 |
| Terminal Manager | 0.8.19 |
| Desktop Node UI | 0.7.8+9 |

The app version is `0.7.8` (build 65). Node runtime, Terminal Manager and
Desktop Node UI retain independent component versions. Artifact filenames and
manifests include the product version, platform, architecture and signing mode.

## What's included

See [the 0.7.8 release notes](DRAFT.md) for Android installation progress, LiveKit startup, device trust and playback. The signed Android workflow produces three ABI-specific APKs plus SHA256SUMS. The packaging workflow builds desktop clients and Node bundles on version changes or manual dispatch. The separate preview workflow checks the three main runs in [preview.json](preview.json) before publishing a GitHub prerelease.

## Compatibility and release status

Application ID: `app.loom.messenger`; Docker Node home: `/opt/loom-node`. See [standalone data paths](../README.md#host-a-home-node).
The beta uses the Loom protocol, discovery and recovery namespaces. It does not
silently import, delete or replace another application's identity or data.
Keep recovery exports; see [compatibility](../docs/compatibility.md).

This is a beta engineering preview, not a stable release or an independent
security audit. `release/version.json` remains `published: false` until the
separate publisher-signing, provenance and verification requirements are met.
Android release builds use the existing protected production keystore through
the `loom-release-signing` environment; the pipeline never creates a new
signing key. Unsigned-engineering Android APKs are not installable as-is.
Windows and Linux packages are unsigned; macOS packages are ad-hoc signed and
are not Developer ID signed or notarized.

Before relying on a deployment, test physical-device behavior, background
delivery and real cross-network calls. Retain identity and recovery backups
before upgrading.
