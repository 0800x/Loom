# English Loom product captures

The capture target is `apps/loom/test/product_screenshots_test.dart`.
It renders the production messenger shell with explicit preview fixtures:
Maya Brooks, Ethan Cole, Leo Hart, Iris Lane and Finn Wells. These are fictional
names, not contacts loaded from an account. Domains use reserved `.example` names.
No account credentials, phone notifications, build paths or real conversations
should appear in published images.

## Capture on the Windows development machine

From the repository root, with Flutter and dependencies available:

```powershell
Set-Location .\apps\loom
flutter pub get
if ($LASTEXITCODE -ne 0) { throw 'Dependency resolution failed' }
$env:LOOM_UX_EVIDENCE = '..\..\docs\screenshots\loom-current'
try {
    flutter test test/product_screenshots_test.dart
    if ($LASTEXITCODE -ne 0) { throw 'Product capture failed' }
} finally {
    Remove-Item Env:LOOM_UX_EVIDENCE -ErrorAction SilentlyContinue
}
```

Linux/macOS:

```bash
cd apps/loom
flutter pub get
LOOM_UX_EVIDENCE=../../docs/screenshots/loom-current \
  flutter test test/product_screenshots_test.dart
```

Outputs cover English/LTR chat list and conversation, light/dark/OLED, mobile
390×844 and desktop 1440×960. Fonts are loaded from the app's actual font manifest.
Glass quality is disabled for deterministic widget captures: these are not GPU
blur/native-runner screenshots. They also do not prove camera, calls or recording
integration works. Visually inspect every generated PNG before publishing.

The messenger job in [Repository checks](../.github/workflows/checks.yml) uploads the rendered PNGs as messenger-previews. The [0.6.5 capture manifest](screenshots/loom-current/provenance.json) records the source revision and hashes of the images retained after review. Desktop conversation captures include both panes. The audio call uses a simulated engine. The profile uses the built-in preview identity. The attachment picker uses the run’s own screenshots as a simulated album. Capturing the whole navigator also captures Flutter’s debug ribbon in that fixture. It is absent from release builds.
