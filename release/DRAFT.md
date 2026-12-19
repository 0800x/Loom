# Loom 0.6.5 · Android build 41

This public alpha follows 6.4.0 (build 40). The displayed version now uses the 0.6.x series. Android uses the higher build code and the existing signing identity for updates.

- Select audio or video directly in the conversation menu. Search replaces the contact name in the header and leaves your draft intact.
- The composer keeps its controls aligned while text grows. Hold for a video note, slide up to lock, then stop and review the circular preview.
- Snapp Maps is suggested for Iran. Open the selected point in the Snapp viewer or switch to OpenStreetMap if tiles fail.
- Music playback prepares the mobile media session on startup and synchronizes the queue and seek position with system controls.
- Registration asks for a display name, username and password in separate steps. You can go back without losing input.

Back up your recovery kit before updating. This alpha has not received an independent security audit. Camera, call and background playback behavior can vary across devices. The protocol epoch, Node and manager versions are unchanged.

Android APKs are signed with the existing certificate. Most Android phones use arm64-v8a. Windows, Linux and Node packages are unsigned. macOS packages use ad hoc signatures without notarization. Verify downloads against SHA256SUMS.

This preview includes standalone Node source bundles and manager binaries for testing. It does not update the server installer channel or publish new container images.

Built from [4367d76c4d0b](https://github.com/0800x/Loom/commit/4367d76c4d0b29a1e89d0fd29800cfe4e7afb5d5). The preview tag also includes publication automation, release notes and screenshot updates.
