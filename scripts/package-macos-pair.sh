#!/usr/bin/env bash
# Run from the repository root on a single macOS runner.
set -euo pipefail
for arch in arm64 x64; do
  (
    if [[ "$arch" == arm64 ]]; then RUST_TARGET=aarch64-apple-darwin; APPLE_ARCH=arm64; else RUST_TARGET=x86_64-apple-darwin; APPLE_ARCH=x86_64; fi
    rustup target add "$RUST_TARGET"
    cargo build --locked --release --target "$RUST_TARGET" --manifest-path native/loom_mls/Cargo.toml
    cd apps/loom
    flutter pub get
    python ../../scripts/prepare-native-package-config.py .
    dart --packages=.dart_tool/package_config.json ../../scripts/check-native-package-config.dart .dart_tool/package_config.json
    # SwiftPM can leave a partial remote binary artifact after a failed GitHub download.
    SPM_ARTIFACT="$HOME/Library/Caches/org.swift.swiftpm/artifacts/https___github_com_webrtc_sdk_Specs_releases_download_150_7871_01_WebRTC_xcframework_zip"
    build_ok=0
    for attempt in 1 2 3; do
      rm -rf "$SPM_ARTIFACT"
      log="$RUNNER_TEMP/flutter-macos-config-$attempt.log"
      if flutter build macos --no-pub --release --config-only --split-debug-info="$RUNNER_TEMP/loom-symbols/macos-${arch}" >"$log" 2>&1; then
        cat "$log"
        build_ok=1
        break
      else
        status=$?
      fi
      cat "$log"
      if ! grep -Eiq 'failed downloading|already exists in file system|timed out|HTTP.*(502|503|504)|connection reset|network connection was lost' "$log"; then
        exit "$status"
      fi
      if [[ "$attempt" -lt 3 ]]; then
        echo "Transient SwiftPM download/cache error; retrying ($((attempt + 1))/3)"
        sleep "$((attempt * 10))"
      fi
    done
    [[ "$build_ok" -eq 1 ]] || { echo 'SwiftPM WebRTC artifact did not resolve after 3 attempts' >&2; exit 1; }
    LOOM_CLANG_MAPPING="-ffile-prefix-map=$GITHUB_WORKSPACE=/loom -fdebug-prefix-map=$GITHUB_WORKSPACE=/loom"
    LOOM_C_FLAGS='OTHER_CFLAGS=$(inherited) '"$LOOM_CLANG_MAPPING"
    LOOM_CXX_FLAGS='OTHER_CPLUSPLUSFLAGS=$(inherited) '"$LOOM_CLANG_MAPPING"
    LOOM_SWIFT_FLAGS='OTHER_SWIFT_FLAGS=$(inherited) -file-prefix-map '"$GITHUB_WORKSPACE=/loom"
    LOOM_LD_FLAGS='OTHER_LDFLAGS=$(inherited) -Wl,-oso_prefix,'"$GITHUB_WORKSPACE/"
    xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner -configuration Release -derivedDataPath build/macos-$arch ARCHS="$APPLE_ARCH" ONLY_ACTIVE_ARCH=NO CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=NO "$LOOM_C_FLAGS" "$LOOM_CXX_FLAGS" "$LOOM_SWIFT_FLAGS" "$LOOM_LD_FLAGS" build
    APP=$(find build/macos-$arch/Build/Products/Release -maxdepth 1 -name '*.app' -print -quit)
    test -n "$APP"
    cp "../../native/loom_mls/target/$RUST_TARGET/release/libloom_mls.dylib" "$APP/Contents/Frameworks/"
    install_name_tool -id '@rpath/libloom_mls.dylib' "$APP/Contents/Frameworks/libloom_mls.dylib"
    # Remove Mach-O debug symbol tables (including absolute N_OSO paths)
    # before signing; keep runtime symbols and load commands intact.
    python ../../scripts/strip-macos-debug.py "$APP"
    codesign --force --deep --sign - "$APP"
    codesign --verify --deep --strict "$APP"
    EXECUTABLE=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")
    lipo "$APP/Contents/MacOS/$EXECUTABLE" -verify_arch "$APPLE_ARCH"
  )
  (
    APP=$(find apps/loom/build/macos-$arch/Build/Products/Release -maxdepth 1 -name '*.app' -print -quit)
    test -n "$APP"
    python scripts/release.py inspect-native "$APP/Contents/Frameworks/libloom_mls.dylib" "$arch"
    mkdir -p dist
    ditto -c -k --sequesterRsrc --keepParent "$APP" "dist/Loom-$LOOM_VERSION-macos-${arch}-adhoc.zip"
    STAGE="$RUNNER_TEMP/loom-$arch-dmg"
    mkdir -p "$STAGE"
    ditto "$APP" "$STAGE/$(basename "$APP")"
    ln -s /Applications "$STAGE/Applications"
    DMG="dist/Loom-$LOOM_VERSION-macos-${arch}-adhoc.dmg"
    hdiutil create -volname Loom -srcfolder "$STAGE" -format UDZO -ov "$DMG"
    hdiutil verify "$DMG"
    MOUNT="$RUNNER_TEMP/loom-$arch-dmg-mount"
    mkdir -p "$MOUNT"
    hdiutil attach "$DMG" -readonly -nobrowse -mountpoint "$MOUNT"
    codesign --verify --deep --strict "$MOUNT/$(basename "$APP")"
    test -f "$MOUNT/$(basename "$APP")/Contents/Frameworks/libloom_mls.dylib"
    hdiutil detach "$MOUNT"
    python scripts/audit-artifact.py dist
    python scripts/test-build-metadata.py
    python scripts/release.py manifest --directory dist --platform macos --arch "$arch" --signing adhoc-engineering --toolchain 'flutter=flutter --version' --toolchain 'rust=rustc --version'
    mv dist "dist-$arch"
    # Keep only verified archives between builds on the hosted runner.
    rm -rf "apps/loom/build/macos-$arch" "$STAGE"
  )
done
