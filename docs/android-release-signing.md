# Android distribution signing

Loom's Android application ID is `app.loom.messenger`. Updates must use
the same distribution key. Builds never create or replace that key, and
missing credentials never fall back to debug signing.

## Signed Android workflow

The [Android workflow](../.github/workflows/android.yml) runs on main for a change to release/version.json or the workflow itself. It also supports manual dispatch on main. Updates must reuse the existing identity in the protected loom-release-signing environment. Do not initialize a new key for an update.

| Secret | Value |
| --- | --- |
| LOOM_ANDROID_KEYSTORE_BASE64 | Base64-encoded private keystore |
| LOOM_ANDROID_STORE_PASSWORD | Keystore password |
| LOOM_ANDROID_KEY_PASSWORD | Private-key password |
| LOOM_ANDROID_KEY_ALIAS | Key alias |

The environment variable `LOOM_ANDROID_CERT_SHA256` contains the approved public certificate digest. The signing step decodes the keystore into the ephemeral runner's temporary directory and removes it on exit. Only that step receives signing credentials. Missing credentials fail the build.

All three ABI-specific APKs must pass the native library inspection and apksigner verification against the approved digest. The workflow uploads the APKs and SHA256SUMS together as an Actions artifact. Public distribution is a separate operation.

Android signing does not provide Windows Authenticode or Apple Developer ID.
The Windows installer/portable bundle remain unsigned engineering builds;
macOS ZIP/DMG builds are ad-hoc signed and are not notarized distributions.

## Local builds using an existing key

For an existing key, provide all four environment credentials:
`LOOM_ANDROID_KEYSTORE` (file path), `LOOM_ANDROID_STORE_PASSWORD`,
`LOOM_ANDROID_KEY_PASSWORD` and `LOOM_ANDROID_KEY_ALIAS`.
Alternatively, create the ignored `apps/loom/android/key.properties` with
`storeFile`, `storePassword`, `keyAlias` and `keyPassword`.
Use forward slashes for Windows paths; relative paths resolve from the
Android directory. Environment credentials take precedence as a complete
set. Partial sets, missing private keys, wrong passwords and debug
certificates are rejected.

```powershell
pwsh -NoProfile -File .\scripts\build-android.ps1
```

This build helper reuses signing configuration and never generates a key.
