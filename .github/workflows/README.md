# Actions

- **Repository checks** runs on pull requests and main. It checks release contracts and runs the shared validation script with read-only permissions.
- **Signed Android** runs on a main version or Android workflow change or manual dispatch on main. The protected loom-release-signing environment supplies the existing identity. Download the three verified APKs and SHA256SUMS from the successful run. No fallback key or unsigned output is accepted.
- **Desktop and Node packages** builds Linux, Windows, macOS and Node bundles on demand.

These jobs upload build artifacts. They do not publish public releases or push changes.
