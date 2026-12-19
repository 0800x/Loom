# Actions

- **Repository checks** runs on pull requests and main. It checks release contracts and runs the shared validation script with read-only permissions.
- **Signed Android** runs on a main version or Android workflow change or manual dispatch on main. The protected loom-release-signing environment supplies the existing identity. Download the three verified APKs and SHA256SUMS from the successful run. No fallback key or unsigned output is accepted.
- **Desktop and Node packages** builds Linux, Windows, macOS and Node bundles on version changes or manual dispatch.

- **Publish verified preview** runs only for an explicit `Publish verified alpha ` commit updating `release/preview.json` on main. Set the version, full source revision and successful checks, Android and packages run IDs. It verifies source, manifests, ABI and checksums, refuses tag replacement and publishes a prerelease at the current main commit with the build revision recorded in the release notes and manifest. Only this job needs release write access. It has no signing credentials.
