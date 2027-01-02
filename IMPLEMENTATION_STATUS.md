## 0.8.7 media interoperability hotfix

- [x] Confirmed deployed Flutter padded attachment keys were rejected by Web. Dart 3.14.5 independently reproduced rejection of an unpadded Web key. Both senders now emit padded keys so deployed Flutter can receive new files. Both upgraded readers accept only canonical padded/unpadded 32-byte media keys, preserving strict token parsing and AES-GCM authentication.
- [x] Web descriptors now keep waveform within prior Flutter limits and put video MIME in an additive field. Flutter recognizes old Web MIME and waveforms. Preserve full sender authority including local HTTPS ports. Publish the attachment URL using the configured Node endpoint.
- [x] Shared fixture generated with independent Python AES-GCM; Web tests passed 83/83 including legacy key decoding and tamper rejection. Real Node integration tests validate advertised authority and actual downloaded bytes.
- [ ] Verify on the installed Android and Windows browser using the same node. Existing cross-node forwarded attachment URLs and mismatched advertised authorities may still need resending. No certificate bypass or arbitrary origin fetch.
- [ ] Build/test signed Android 0.8.7+78, embedded Web 0.8.7 and Node 0.10.28; publish after verification.

## 0.8.6+77 Android file hotfix

- [x] [Published Android 0.8.6](https://github.com/0800x/Loom/releases/tag/v0.8.6) from 61843af3b4e11e8703de3ba3ea9bd79572932df7. All three public downloads matched SHA256SUMS. Desktop and Node downloads remain on 0.8.5.
- [x] [Upgrade on Android 15 x86_64](https://github.com/0800x/Loom/actions/runs/53223519930/job/164819588408) retained UID across 4076 → 4077 on a clean emulator. Subsequent Dart formatting and a braces-only change passed [repository checks](https://github.com/0800x/Loom/actions/runs/53223519974). The Flutter suite passed 612 tests with 25 skipped. The Web guest camera test timed out once and passed on retry. Physical-device validation remains open.

- [x] Open a searchable local file list in Loom first. Keep Android Documents optional. Accept single content shares with explicit selection and confirmation. No broad storage permission.
- [x] [API 35](https://github.com/0800x/Loom/actions/runs/53221499667/job/164813118182) imported a MediaStore content URI from an Android SEND intent. The file matched before and after authenticated attachment encryption. [All three APKs](https://github.com/0800x/Loom/actions/runs/53221499646/job/164817166678) matched the approved signer. [Flutter](https://github.com/0800x/Loom/actions/runs/53221499636/job/164813108214) tested local folder navigation, filtering and selection with a Persian filename. The separate suite stopped on Dart formatting. Applied the formatter to all five files.
- [ ] Verify on the affected handset. Android scoped storage can hide downloads. From another app share a file to Loom, then open a chat and select Attach → File → Shared file.
- [ ] Confirm encrypted delivery and retry on two physical devices. Node 0.10.27 remains compatible.

## 0.8.5 public release

- [x] [Published as Latest](https://github.com/0800x/Loom/actions/runs/53214943288) at 840094590687c566d958672b513983bbd6b074b2. Verified 40 assets. Only BUILD-MANIFEST.json and SHA256SUMS differ from RC6. The build input in version.json records RC6. The published tag and source revision are in preview.json.
- [x] Both Linux architectures selected v0.8.5 from the live GitHub feed with the preview helper. Nine updater tests passed. Pinned easy.sh to both archive pairs. Existing Android checks require opt-in and manual installation. Offline devices cannot receive a forced upgrade.
- [ ] Test on physical devices and populated stores and finish the [security review](docs/security-0.8.5.md). Keep remaining cosmetic work for 0.8.6.

## After publication on main

- [x] A remembered Web account now stops playback and drops its session in sibling tabs after a successful logout. Token updates recheck account, device and previous refresh token under the existing vault lock. No storage format change. Local build and 82 Vitest cases passed. Chromium verified playback cleanup with another account still signed in and a delayed real Node token rotation after a wipe with the storage event suppressed. These are browser tests, not handset evidence.
- [x] [Hosted Chrome on 3e8bdd0](https://github.com/0800x/Loom/actions/runs/53275092667/job/164984566887) passed both mobile album cases and both encrypted gateway scenarios.
- [x] Web A album editing preserves a bounded undo and redo history per file. Thumbnails reflect committed edits. Removed and acknowledged tiles release their layer bitmaps. Local production build, 81 Vitest tests and four Chromium editor and gallery cases passed. At 360 × 780 the new case cancelled upload two, retried without resending the first photo and verified the Persian caption and decoded dimensions of all three images after reload. Synthetic media, no physical handset.
- [x] [Checks on c3d1299](https://github.com/0800x/Loom/actions/runs/53269827810/job/164967687257) passed the direct SFU test and both encrypted gateway scenarios, including a camera grant delayed until after removal. Continue monitoring intermittent connectivity on devices.
- [ ] [Gateway on 8a309ed](https://github.com/0800x/Loom/actions/runs/53268687308/job/164963989777) recorded 402 encoded guest frames but a second connection still connecting with no inbound RTP. Use the supported /rtc gateway directly and request full ICE checks. Verify recurrence and Android interoperability.
- [x] Dismiss posted Web notifications by slot on logout and by category when alerts are disabled. The Web build and 81 local tests passed. Local full Chrome could not start its singleton socket. [Hosted Chrome](https://github.com/0800x/Loom/actions/runs/53269361959/job/164966246672) passed all five notification cases, including two-slot logout and injected push on a stopped worker. Direct SFU connection timed out. Restrict dual connections to the Loom gateway and retain native single-connection support for direct SFU access.
- [x] [Both gateway scenarios](https://github.com/0800x/Loom/actions/runs/53263798151/job/164948630091) passed on f820b4c. Web now checks the room and grant again between acquiring microphone or camera input and publishing. Leaving or withdrawal cancels pending capture. Mute and camera stop release the input. Local Web build and 81 Vitest cases passed, including 12 capture lifecycle cases. Physical device checks remain open.
- [ ] [Gateway CI](https://github.com/0800x/Loom/actions/runs/53262870410/job/164945641480) timed out on both remote cameras in case 2. Serialize new microphone, camera and display publications while allowing mute and stop. Case 2 now delays microphone permission and checks the camera interlock. Collect aggregate RTP counters on startup failure. Local Web build and 69 Vitest cases passed. Check for recurrence and verify on devices.
- [x] Web stops microphone and camera input when the recording page is hidden. Active clips go to review. Releasing before permission arrives discards the delayed stream. Five Chromium tests passed locally with synthetic media, including backgrounding an unlocked voice recording and a locked round video. Physical Android app switching and browser suspension remain unverified.
- [x] [Chrome CI](https://github.com/0800x/Loom/actions/runs/53256874162/job/164926688657) passed both encrypted gateway scenarios and four notification routing cases. An existing tab now acknowledges the link before the worker considers delivery complete. DevTools push injection restarted a stopped worker with no Loom windows. External provider delivery and OS notification clicks remain open.

- [x] [Flutter regression test](https://github.com/0800x/Loom/actions/runs/53250683266/job/164907014386) passed for mixed desktop and Android releases. The [Web gateway test](https://github.com/0800x/Loom/actions/runs/53250683266/job/164907014112) still saw a muted guest camera. Allow up to two authorized resubscriptions per continuous video stall and capture playback flags on test failure. Local Web build and 69 tests passed. Physical camera and background playback remain unverified.

- [x] Desktop update selection now checks each public release for an uploaded package matching the current ABI before ranking versions. The Android-only 0.8.6 release no longer masks 0.8.5 desktop assets in this source. Existing installed binaries retain the old behavior. Added mixed-feed regression coverage for Windows, Linux and macOS.

- [x] Both guides include the checksum list digest and all 25 direct package and checksum links. Five Chromium screenshots use synthetic media. The mixed album test now checks photo order after reload and original bytes after navigating back from video.
- [ ] [Gateway test on c4b7ed2](https://github.com/0800x/Loom/actions/runs/53219409295/job/164806223505) saw a live but transport-muted camera on the owner for 20 seconds. Web group rooms now use a single VP8 camera layer with a 540p capture target and explicit roster subscriptions independent of tile layout. This can increase inbound bandwidth for small or hidden tiles. The Web build and 69 local tests passed. Verify repeated SFU joins, background behavior, bandwidth and physical Android interoperability. This change is outside the published packages.

## Build history

- [x] [RC6](https://github.com/0800x/Loom/releases/tag/v0.8.5-rc.6) published from 604e225e4fa48f20cb3b41bfffaf8dd7d94080a4. All 40 assets checked against GitHub digests, including the checksums file. Keep the device and security gates open until verified.

- [x] Easy Node validates the replacement IP/DNS leaf and matching key before moving the active TLS directory. Failed issuance cleans up staged keys. The operator share file now contains only the parsed certificate, matching the public download. Clients still require independent fingerprint confirmation.
- [x] Eight local Node TLS and landing tests passed, including bad renewal and backup recovery checks. Easy HTTPS self-test passed with an OpenSSL fixture. The full validation script now also exercises the Go issuer without DNS. Go issuer and physical client enrollment were not run locally.
- [x] [RC5 repository checks](https://github.com/0800x/Loom/actions/runs/53182135799) and [Android emulator voice tests](https://github.com/0800x/Loom/actions/runs/53182135711) passed on 4a44276 before these TLS changes. Device validation remains open.

- [x] [Gateway run on 0f667f4](https://github.com/0800x/Loom/actions/runs/53178616169/job/164676947057) saw a live but transport-muted guest camera for 20 seconds. Web now drops a stalled enabled video subscription once after five seconds of sustained mute. A fresh roster and encryption check is required to subscribe again. Intentional mute and hidden tabs do not trigger recovery.
- [x] Local web build and 69 Vitest cases passed. The added gateway case injects the mute flag after real frame delivery and checks for a replacement tile with decoded frames. It does not simulate physical-device interoperability.

- [x] [API 35 offline test](https://github.com/0800x/Loom/actions/runs/53178616219/job/164676947069) passed on 0f667f4. Human Persian and English M4A recognition, emulator AAC recording/decoding and cancellation passed. The device test uses a debug entry point. Physical audio and encrypted Android ↔ Web calls remain open.
- [x] Refreshed the three-second Flutter renders with separate direction icons and mapped local document startup failures to an actionable WebView message.

- [x] [Android API 35 on 84fdecf](https://github.com/0800x/Loom/actions/runs/53143925634/job/164567698030) stalled at the page stage before TinyASR reported model loading. Start the bundled script explicitly on the marked local document, fail fast on missing startup and keep network access blocked.
- [x] Chromium exercised the Android bootstrap with verified model assets and synthesized Persian and English WAVs. Both returned expected keywords with transcription errors. Live open and finish, corrupted pack rejection and wrong document rejection passed. This does not verify Android WebView or microphone capture.

- [x] Web voice transcription can be cancelled during download and decoding. Pending operations stop updating the bubble after cancellation or timeout. Unrelated account storage events no longer clear transcripts. Worker deadlines cover pack operations and clip inference.
- [x] Local build, 67 Vitest tests and Chromium with the three verified TinyASR files passed. The Persian input was synthesized with eSpeak NG. A separate controlled decoder test covered cancellation, a late rejection, retry and an injected timeout. These checks do not establish physical Android microphone or WebView behavior.

- [x] Cold Web notification links can select a remembered account before opening IndexedDB, even when the default account is signed out. Confirmation changes only the current tab. Retry preserves the chat fragment after an offline launch.
- [x] Local Web build, 67 Vitest tests, four Node push tests and three Chromium routing cases passed. The loopback HTTP listener was stopped and restarted for one case. The others used synthetic notification events or a simulated network failure. Closed-browser provider delivery and installed-device checks remain open.

- [x] Candidate metadata for Web 0.8.5, Flutter 0.8.5+76 and Node 0.10.27. Node suite passed 192 cases locally. Moderated removal closes the shared room. New sessions use fresh room IDs. Device revocation requires MLS roster cleanup before starting another call.
- [x] Web and Android inline transcript layouts with collapsible text and an Android clip cancellation token.
- [x] [Signed Android upgrade to RC6](https://github.com/0800x/Loom/actions/runs/53214161412/job/164789642096) passed on API 35 x86_64. Both published APK hashes matched. Build 4076 launched over 4075 with the same package UID and no populated account.
- [ ] Verify upgrades with populated accounts and real Android and browser media, including reconnection and membership changes. Room retirement interrupts calls. It does not exclude an existing MLS member from future keys or implement in-place key rotation.

- [x] [Web](https://github.com/0800x/Loom/actions/runs/53104261502/job/164443794506) and [Flutter](https://github.com/0800x/Loom/actions/runs/53104261502/job/164443794626) on bed145c passed, including MLS group media, wrong-key refusal, TURN, SQLCipher migration, key replacement and Flutter analysis. [Full validation](https://github.com/0800x/Loom/actions/runs/53104261502/job/164443794696) and contracts passed. The separate manager job was skipped. See the [test scope](docs/security-0.8.5.md).
- [x] Chromium passed 27 cases on bed145c with local direct calls limited to signaling. After synchronizing chat selection with the delivery tick, Firefox 140.0.2 passed all seven cases in the new configuration and Chromium passed three targeted cases. The TypeScript to Python checks passed all five cases. Removed the disposable mnemonic capture and default trace retention. The bilingual READMEs now show an eight-frame Chromium capture of photo editing and receipt.

- [x] Adapted the Web A contact list and floating action to local Loom contacts. Persian variants match in search without altering destination addresses. Checked keyboard selection, nested Back, focus on incoming messages and single delivery after offline retry with Chromium and a local Node. Web build and 67 Vitest cases passed. Recovery negative tests now use a fixed invalid checksum.
- [x] Verified the migration harness with SQLCipher 4.10.0 using the pinned Linux plugin source and standalone Dart. Invalid replacement keys now drop the previous configuration. The new CI step checks migration and key replacement.
- [ ] Verify a signed upgrade on physical Android with existing secure storage, pending sends and account switching before release.

- [x] Web music now shows cover art on narrow screens, retains embedded titles and thumbnails for up to 12 recently played tracks in the current queue, and passes album names to Media Session. Thumbnails are generated locally at up to 512px. Closing the player or wiping the session releases the artwork.
- [x] Web build and 64 Vitest tests passed locally. Three Chromium music scenarios passed with a local Node. The artwork case used silent WAV with ID3 tags and a generated PNG. An extended run verified that artwork could be decoded before logout and could no longer be loaded after logout, including after switching to the chat list. Physical lock screen and background audio remain unverified.

- [x] [Web CI on 61b7abf](https://github.com/0800x/Loom/actions/runs/53085032347/job/164383334691) measured the album during mobile navigation. Wait for both edges to fit within 360px and keep the minimum height check. Use distinct accounts for repeats. Three consecutive Chromium runs passed locally.
- [x] Web remote cameras and shared screens support native fullscreen where available. Local Chromium with a canvas and synthetic track attachment verified tap, Enter, Space and removal at 360 × 780. Web build and 63 Vitest cases passed.

- [x] Group display capture on Web now checks the call again after the browser chooser returns. Leaving or losing permission invalidates pending captures. Muted remote video tiles detach immediately. Local web build and 63 Vitest cases passed.
- [x] [Checks on 7c2fce8](https://github.com/0800x/Loom/actions/runs/53085409805/job/164384611770) passed both group screen-share cases through the Node gateway, including fullscreen, explicit stop, participant removal and a late chooser result. The local SFU could not start because netlink was unavailable. The browser cases use a generated canvas and do not verify device capture, Android interoperability or physical media.

- [x] [Checks on 1cbe7b5](https://github.com/0800x/Loom/actions/runs/53072665327) passed before the mixed gallery work, including Flutter interaction tests and analysis.
- [x] Web A albums now lay out ordinary videos alongside photos. The gallery opens from either tile, decrypts videos on demand, pauses playback on navigation and retries failed requests. Downloads reuse the current account's cached blob. New Web messages preserve supported video MIME types inside the encrypted attachment descriptor. Existing clips without type metadata still use the legacy fallback.
- [x] Local web build, 56 Vitest tests and five Chromium scenarios against a local Node passed. The mixed album case used generated PNGs and a canvas WebM at 360 × 780. It verified reload, a rejected download, retry, video decoding, keyboard focus, touch swipe, pause, two zoom taps and byte-identical downloads without further requests. Physical touch, Safari and native-to-Web codecs remain unverified.

- [x] [Web CI on 5ccd107](https://github.com/0800x/Loom/actions/runs/53072187476/job/164342015102) passed the new recording tests, local SFU, TURN and MLS gateway scenarios. The local Chromium run passed 24 cases with direct calls limited to signaling. The optional Persian ASR fixture and live SFU were not enabled locally.
- [x] Flutter uses the same release decision for voice and video. Only the gesture that successfully finishes an unlocked recording can request automatic submission. Stop on a locked recording keeps a draft for review. The queued upload retains the callbacks selected at submission.
- [x] Dart 3.14.5 ran all 14 shared media draft scenarios with a fake recorder and temporary files. Focused controller and scenario analysis passed. Flutter widget execution and physical camera, microphone, orientation and permission checks were not run locally.

- [x] [Checks on e24b1e3](https://github.com/0800x/Loom/actions/runs/52946712096) passed, including Manager, before the recording changes.
- [x] Web now sends both voice and round video on ordinary hold release. Sliding up keeps recording until Finish opens review. An upload failure opens review for manual retry only if the original recorder is still mounted. Ported Web A round playback, touch ring seeking and keyboard controls for video messages. Ordinary videos retain browser controls.
- [x] Local web build, 55 Vitest tests and three Chromium scenarios against a local Node passed. At 360 × 780 these covered cancellation, direct send, locked review, Persian captions, offline Persian synthesis playback state, ring seeking with media time checks, and a rejected upload followed by one manual retry. Camera, microphone and touch were synthetic. No physical device, audible output, camera switching or A/V sync verification.

- [x] [Checks at aa2640d](https://github.com/0800x/Loom/actions/runs/52910430648) passed Web, contracts, Messenger and the repository suite. The live Manager channel lookup failed before the Docker test. Run Docker independently of the external lookup.
- [x] Added bounded Git tag discovery for publisher API outages with full revision matching against the published asset. Added an optional protected loopback HTTP proxy file for Manager transfers and the preview helper. Nine Python updater tests, Go tests and vet passed. The local isolated Manager network check could not resolve external hosts. Keep CI network validation enabled.

- [x] [Flutter validation on d1c0f95](https://github.com/0800x/Loom/actions/runs/52909869493/job/163804562728) passed 100 design tests, 247 interactions, 15 preview cases and analysis. Local Web build, 55 Vitest tests and an OpenMLS round trip in Chromium passed.
- [x] Candidate installation now stages each replacement beside its destination and checks container state and local files again after loading the image. Verified open handles, permissions, failed copy preservation and staging cleanup on a temporary filesystem.
- [x] [Manager CI](https://github.com/0800x/Loom/actions/runs/52946712096/job/163925992132) passed running and stopped Docker upgrade checks and published channel lookup. The stopped path only handles existing containers. A successful stopped install cannot confirm readiness until startup. Single-file replacement does not make the entire installation transactional.

- [x] Native media now checks source grants and connected state during subscription and display. Reject stale joins, ignore delayed heartbeat/control revisions and leave on a failed revocation. Test physical Android and desktop media separately.
- [x] [Web CI on 541b154](https://github.com/0800x/Loom/actions/runs/52909111901/job/163802101775) timed out waiting for remote video through the MLS gateway. LiveKit samples dimensions and visibility at attach. Mounted video before attaching and reserved initial dimensions. [Web CI on d1c0f95](https://github.com/0800x/Loom/actions/runs/52909869493/job/163804563061) passed two independent gateway calls with advancing video and nonzero audio on both ends. The separate incorrect-key receiver rendered zero frames and no audio. Keep the release blocked pending stability and device testing.
- [x] Compared the two local Go 1.27.2 Linux Manager builds at 541b154 against the digest-verified [CI artifact](https://github.com/0800x/Loom/actions/runs/52909111901/job/163802101847). amd64 was identical. arm64 differed only within the two ELF build ID notes at offsets 0xf78 through 0xfff. No arm64 execution test.

- [x] Linux updater rejected a downgrade redirect and a mismatched TLS certificate in a loopback proxy test. Eight tests passed. Rechecked the published amd64 ZIP through the new HTTPS handler. No installation ran.
- [x] Both READMEs now use seven Flutter widget renders from 7d6ea28 and refreshed browser captures of group chat and music. Checked all 13 local images per language. The standalone disc player now inherits app fonts. The new font assertion and Flutter analysis passed in [Messenger CI](https://github.com/0800x/Loom/actions/runs/52909111901/job/163802101805). Both player renders now show readable text and are linked above the Web gallery in English and in the native gallery in Persian.

- [x] Linux preview downloads now report bytes, throughput and ETA when size is known. The Manager parses bounded progress records and distinguishes lock contention. The helper retries interrupted transfers twice, checks available space and verifies the digest before extraction. Production source updates stream the Git archive into a private file while hashing it.
- [x] Seven updater tests, Manager tests and go vet passed. The updated downloader verified all 135,889,933 bytes of the published 0.8.4 amd64 upgrade ZIP and the ZIP integrity check passed. No live installation was modified. Persian upgrade instructions now use 0.8.4 pins for both Linux architectures.
- [x] [Web and Messenger checks on 7d6ea28](https://github.com/0800x/Loom/actions/runs/52907843471) passed. Local Node tests passed 192/192. All five TypeScript/Python interoperability checks passed. The Linux amd64 packaging rehearsal built the Manager, source bundle, standalone tar and offline ZIP with the published baseline version label. Both Easy self-tests and artifact identity audit passed. These were local engineering builds, not a new release.
- [ ] Verify deployed proxy configurations, automatic policy, stopped-node recovery and rollback on a disposable Docker deployment. The verified digest does not replace independent publisher signing.

- [x] [Web CI on b717ee6](https://github.com/0800x/Loom/actions/runs/52907243059/job/163795874347) passed the MLS group call through Loom Node and LiveKit, including two-way video, audible signal measurement, matching comparison codes and playback cleanup on removal. Test inputs were synthetic. Direct TURN, screen switching and the separate incorrect-key case passed. The Web client now checks account/device pairs against MLS membership and rejects stale revisions. Temporary vault buffers are cleared after use.
- [x] The local browser run passed 22 cases with direct calling restricted to signaling. Persian TinyASR passed separately with synthetic speech. Both READMEs show the actual recording and transcript flow. The Web build, type check and 55 Vitest tests passed after the roster changes.
- [x] Standalone Dart and SQLCipher 4.6.1 verified interrupted migration, WAL recovery, wrong-key refusal, preserved staging files and schema counts. Reproduce with packages/loom_storage/tool/check_cipher_migration.dart. See the [security review](docs/security-0.8.5.md).
- [ ] Verify a signed Android update with existing accounts, native-to-Web media, key changes and physical-device routing. Complete remaining ports, security and distribution checks before publishing.

- [x] Temporary Web logins use an in-memory store for the session, including history, MLS journal and outbox. Pending temporary sends are lost on reload. Remembered logout removes the vault, events, recent emoji, caches, outbox and current device journal in one IndexedDB transaction. A failed wipe warns the user at sign-in. This does not revoke other live tabs or guarantee physical erasure.
- [x] Local web build, 53 Vitest tests and five Chromium scenarios passed against a local Node. Verified empty profile stores after logout and during temporary playback, sign-in after temporary reload, recovery after an injected transaction abort, concurrent legacy deletion and remembered account switching. No physical-device coverage. [Web CI on fad54bf](https://github.com/0800x/Loom/actions/runs/52889751307) passed before the logout changes.

- [x] [Checks on 601d760](https://github.com/0800x/Loom/actions/runs/52882431219) passed before the cache changes.
- [x] Web now checks legacy contacts, pins, names and bundles in the same IndexedDB transaction that replaces the old row. An intervening edit or deletion triggers a fresh read. Key/value writes and deletes, event deletion and vault clearing wait for transaction completion. No wire or direct message provider change (ADR 006 remains proposed).
- [x] Local web build and 52 Vitest tests passed. Three Chromium scenarios with a local Node passed for account isolation, remembered vault sealing and a controlled concurrent deletion during legacy migration. Physical devices and power-loss recovery were not tested.

- [x] [Checks on 2e23f25](https://github.com/0800x/Loom/actions/runs/52875210171) passed before the playback work.
- [x] Web music supports Play next and Remove from queue without deleting messages. Seeking while paused updates the player immediately. Playback saves on tab hide and restores after metadata loads. Temporary sessions keep bookmarks in memory. Wiping a remembered account removes its playback history.
- [x] Local Web production build and 50 Vitest tests passed. Two Chromium scenarios with silent WAVs and a local Node checked shuffle, queue edits, song and playlist looping, reload at a saved position, account wipe and temporary-session playback. These tests do not establish audible output, physical-device background playback, artwork or lock screen behavior.

- [x] [Repository checks on f4349f1](https://github.com/0800x/Loom/actions/runs/52866592617) completed successfully before the editor changes.
- [x] Ported Web A layer selection boxes, transform and deletion handles, and snap guides. Text and sticker layers can be duplicated and reordered. Text alignment and color can be changed after placement. Selection controls stay out of exported pixels.
- [x] The Web build and 47 Vitest tests passed locally. Chromium at 360 × 780 passed three consecutive layer runs with synthetic touch input and a local Node. The test drags a sticker, selects it behind another layer, pinches, rotates and scales via the handle, invokes Undo by click, edits a Persian duplicate, and compares the received image to the preview canvas. Physical touch, including tapping Undo immediately after a gesture, remains unverified.

- [x] Web group calls wait for local SDK encryption acknowledgement and check the Node roster, current source permissions, GCM and codecs before subscribing and rendering. Leave on encryption failure. Fixed cancellation cleanup of the MLS exporter bytes.
- [x] Local Node 192 tests, Web 47 tests, MLS 6 tests, Manager Go tests, setup and preview updater tests passed. Web production compilation passed. Chromium acknowledged the LiveKit worker.
- [x] [Chromium with a live local SFU](https://github.com/0800x/Loom/actions/runs/52865536013/job/163657695404) measured 30 advancing frames and nonzero audio at each matching receiver. A third receiver with a different key rendered zero frames and no audio. The fixture uses synthetic sources, test keys and a test roster. It does not cover the gateway, MLS negotiation or physical clients. The later TURN step failed on an unsupported coturn flag.
- [x] Removed obsolete CLI and DTLS flags from the 4.18 TURN fixture and generated Linux config. Local setup tests passed 27 with 3 skipped. Docker was not available locally. [Web CI on 7d20443](https://github.com/0800x/Loom/actions/runs/52865924756/job/163659138590) passed both loopback TURN scenarios, including two-way video, inbound audio packets and switching from synthetic screen capture back to camera.
- [x] Web push now separates notification tags by account and offers Open chat and Dismiss. A click probes controlled tabs for the target slot before sending the chat ID. Missing or unready tabs fall back to a cold link. Web build, 47 Vitest checks and four Node push tests passed. The first Chromium run lacked the MLS bundle. After restoring the local generated MLS module, all 17 scenarios passed with LOOM_SIGNALING_ONLY=1. Chromium with a local Node routed across two accounts and restored the correct saved note after all tabs closed. Push and click events, OS notification display, focus and window launch were simulated. Provider delivery with the browser closed and installed-device tests remain outstanding.
- [ ] Follow up on end-to-end media, revocation, platform coverage, storage migration, security review and deployment tests.

- Group calls on Web now mount a muted local camera preview, prioritize the shared screen and reconcile encrypted remote tracks on reconnect and tab return. TypeScript, Vite and 46 Vitest checks passed, including two simulated media lifecycle checks. An actual LiveKit call between Android and Web remains unverified.
- The preceding Web build passed 16 Chromium scenarios against a local Node with LOOM_SIGNALING_ONLY=1. These include the mobile album retry and split-stream playback with injected tracks. They do not establish device or relay interoperability.

- [Previous CI checks](https://github.com/0800x/Loom/actions/runs/52819684677) passed for contracts, Flutter, Web and the validation suite. The separate manager job was skipped.
- Docker web builds now include the SHA-256 verified TinyASR files by default. Existing installations require a new image. A pre-seeded pack can be reused offline. Web voice messages start transcription after language selection and offer repair after cache eviction. Waveform bins span the whole recording, and transcript text no longer overlaps timestamps.
- Web build and 44 Vitest checks passed. Chromium at 360 × 780 recorded a synthetic Persian sentence, sent it to Saved Messages, installed all three files from a local Loom Node, showed Persian output and recovered after deleting the model cache. Reproduce with node scripts/test-persian-speech.mjs in services/loom_server/web after a speech-enabled build. Some words were inaccurate. Docker image execution, Android WebView and physical devices were not tested.

- Easy Home Node exposes its public TLS leaf at `/Loom-public.pem` on its local HTTPS listener. The landing page explains independent fingerprint comparison in four languages. The console retains the local file and SHA-256 for initial enrollment. If the browser does not trust the endpoint, use the operator's shared PEM. A download never grants trust.
- Six local landing checks passed, including absence of the route on plain HTTP with a forwarded HTTPS header. The Easy self-test passed on loopback with an OpenSSL-generated test leaf covering the IP and local DNS. An untrusted request failed, and the trusted response matched just the leaf. The Go issuer, Windows installer and native enrollment were not run in this environment.
- Fixed Flutter transcript navigation after async work and formatted all three edited Dart files. The previous CI failure involved both lifecycle checks and formatting.

- [0.8.4 release verification](https://github.com/0800x/Loom/actions/runs/52789907309) succeeded for 32 assets. macOS was excluded for this revision only. The package matrix still includes macOS for subsequent coordinated builds.
- Web and Flutter voice gestures now send on ordinary release and retain review after locking. Android voice notes display returned TinyASR text below the player. Web transcription offers pack setup from the message and shows recorded peaks. Web calls reattach streams on visibility and call panel changes.
- Local Web build, 43 unit/integration tests and four targeted Chromium cases passed. Tests covered ordinary release, locked review, simulated transcription, separate media tracks and call signaling. No physical device, Flutter compiler, real group E2EE or production speech pack verification in this pass. Offline IP enrollment and further call diagnostics remain open.

# Loom Web 0.8.4 • implementation status

**Partially Implemented** · Target main · Base 7c6603b783b3f6d759a8169f670c807023055319

Previously published 0.8.3 build revision on main · [6f13b34fe7b7c423081118241df0ab595c6bbab5](https://github.com/0800x/Loom/commit/6f13b34fe7b7c423081118241df0ab595c6bbab5)

## 0.8.4 development · build 75

Client and Web labels advance together. Node 0.10.26, Terminal Manager 0.8.21 and Desktop Node UI 0.8.0+11 keep their independent versions. The published v0.8.3 assets do not include this work.

| Area | State | Implementation and limits |
| --- | --- | --- |
| Recording review | Implemented | Recorder, MediaStudio and RecordingReview use VoiceRecordBar and LiveWaveformRenderer in the composer. Media stays in memory. Device codecs, Safari, switching cameras and A/V sync on real phones need coverage. |
| Attachments | Partially Implemented | AttachmentModalItem, PreviewPlayback and MediaStudio add removal, sequential encrypted sends and playback controls. Each item has independent edits and a caption. Encrypted messages share an album ID. Plain photo sets use a mosaic and mixed or captioned sets use stacked rows. |
| Viewer | Partially Implemented | MediaViewerSlides and MediaAttachment bring double-tap, wheel, pinch, bounded pan, mixed photo/video navigation and vertical dismissal. Physical touch and cross-platform codec checks remain. |
| Speech | Partially Implemented | Reader, synthesis.worker and browserFeatures support opt-in local eSpeak NG WASM or local system voices, playback cancellation, cached pack removal and script-based routing. Arabic-script text maps to Persian in automatic mode. No linguistic detection or naturalness rating. LocalSpeech can transfer a TinyASR transcript into the recording caption. |
| Web A | Partially Implemented | Exact upstream paths and boundaries in [UPSTREAM-NOTICE](services/loom_server/web/UPSTREAM-NOTICE.md). Remaining checklist below includes editor layers, camera switching, real device tests, live dictation and closed-app push. |

### Initial 0.8.4 validation

- Verified · Production Web build, version preflight, 24 Vitest checks and 10 Chromium Playwright cases against a local Loom Node. The call case used signaling only. The media tests used simulated camera and microphone input. No physical device coverage.
- Verified · 360px recording review, encrypted Saved Messages with Persian captions, attachment removal, photo zoom, on-demand Persian synthesis and offline replay after caching. A rapid Back action after rotation originally closed the entire chat. Registering panel history synchronously in useHistoryBack passed three repetitions and the final full suite.
- Not Tested · Naturalness of Persian speech and real mobile audio routing. The local Go toolchain was unavailable for Linux packaging. See the [package workflow](https://github.com/0800x/Loom/actions/workflows/packages.yml) for hosted builds.

## Latest 0.8.4 checkpoint on main

- Ported Web A photo layout for 2–10 consecutive images from one sender on the same day. Retry keeps the album ID and next index when the failed file becomes the active editor. Captions, reactions and failed sends retain full rows.
- Local Web build and 43 Vitest tests passed. Three targeted Chromium cases passed against a local Node. Two OpenMLS peers exchanged group messages and the receiver displayed three album photos. At 360 × 780, an injected HTTP 413 on upload two produced four requests for three photos after retry. The album survived reload and viewer navigation. Recording review and offline Persian read-aloud used simulated input. These runs do not verify physical devices or group calls.
- Inbox Push now retries temporary failures with backoff and rotates batches of 32 devices. An outgoing message no longer masks an incoming notification in the same polling interval. The local Node subset passed all 10 tests. A separate PGlite smoke check exercised the JSONB query.
- On [0af8157](https://github.com/0800x/Loom/commit/0af815723465d2ecb7cd5711ab8ace00049fc1cf), [repository checks](https://github.com/0800x/Loom/actions/runs/52762379509) passed. The separate manager job was skipped. Local Go manager checks, four portable packaging tests and 16 Chromium cases passed. The Linux offline ZIP passed the extracted HTTPS and Web smoke test. The Windows portable archive was cross-built and inspected only. These packages predate the push retry changes.
- A cold chat link opened the right message after closing the last app tab. A simulated push reached the worker, but the headless browser denied notification permission. LiveKit could not start because this runner denied network interface enumeration. Both remain device validation gaps.
- All three TinyASR file hashes matched. The actual pack populated a web draft from synthetic Persian audio. The Android JavaScript adapter ran in Chromium in live and file modes. Some words were wrong. Android WebView and microphone testing remain pending.

- The web production build and 42 unit/integration tests passed locally, including local Node messaging, attachment round trips and call comparison codes. The mobile recording, album and Back flow passed independently in Chromium.
- The web composer supports tap to switch and hold to record, live local dictation, desktop hover and touch emoji controls, saved GIFs and a two-step group wizard. The Android speech pack remembers language and opt-in. Node packaging supports pinned speech assets.
- Independent album drafts, cancellation, image layers, playlist controls, camera switch, screen sharing and push subscription paths need physical device validation. The Windows bundle and installed shortcuts need a Windows smoke test.
- Flutter requires SQLCipher for message history. The web remembered vault uses Web Crypto. Contact records, identity pins, device bundles and display names migrate to individually sealed cache entries on first read. Event ordering, IDs and other browser metadata remain outside the vault. Logout revokes media URLs. The web LiveKit key provider now uses the native PBKDF2 input convention. Test bidirectional encrypted media between Android and web before release. The direct message ratchet migration remains pending.
- Verified two Chromium peers with a temporary local TURN relay, synthetic cameras and microphones. Each received audio bytes and rendered video. The receiver displayed the test screen stream and returned to the camera. The loopback-only host could not establish direct media without TURN. This does not test LiveKit or Android.
- To repeat the relay checks, set LOOM_TEST_TURN_PORT, LOOM_TEST_TURN_USER and LOOM_TEST_TURN_PASSWORD for a disposable TURN listener on 127.0.0.1 and run npm run test:e2e in services/loom_server/web. The test substitutes the ICE configuration and screen picker.
- No new release or download links. Verify package builds and actual push delivery with the browser closed before publication.

## Earlier checklist

Paths below are relative to services/loom_server/web unless otherwise indicated.
Exact source revisions, paths and licensing are in [UPSTREAM-NOTICE.md](services/loom_server/web/UPSTREAM-NOTICE.md).

| Area | State | Evidence and remaining work |
| --- | --- | --- |
| 0 Tracking and distribution | Implemented | Incremental commits, same Node web root. No schema or auth migration. |
| 1 Upstream reuse | Partially Implemented | Web A 205684b and 5ccf8da ports in web-a/. React adapters replace Teact state and Telegram actions. No Telegram service dependency. Full visual comparison pending. |
| 2 Voice and round video | Partially Implemented | Recorder, MediaAttachment, media.ts and web-a composer modules. Stream permissions and interruption cleanup, waveform, clock, pause, lock, drag cancellation, duration, crop, playback and preview. Verify camera switching, real A/V sync, upload retry, background behavior, preview sizing and Safari formats. |
| 3 Editing and sharing | Partially Implemented | MediaStudio uses upstream edit history, undo, redo and round preview. Photo edits, caption retention on Back and local video trimming tested in Chromium. Rich text and sticker parity, album selection, drawing parity, cover selection, viewer zoom/swipes and cross-browser transfer tests remain. |
| 3 Music | Partially Implemented | Player, PlayerSeekLine, mediaSession and bounded in-memory attachment reuse. Verify OS controls, artwork, persistent position, shuffle/repeat, track changes, playlist and background playback on devices. |
| 4 Settings, profile and contacts | Partially Implemented | SearchInput in MessengerLayout, SettingsModal and NewContactModal. Contact IDs, composition guard, keyboard navigation, Persian focus test. Complete profile, privacy, devices, sounds, folders, language, storage, groups, account switcher transitions and Node/DTN controls. |
| 5 Mobile | Partially Implemented | useHistoryBack, windowSize, Modal, App, main.tsx, styles and ConversationView. Chat, attachment, recording, editor tool, emoji, panel, modal and Settings stack, safe areas, keyboard viewport, orientation and draft restoration. Verify platform Back, iOS edge gestures, physical keyboards, sheets, overlays, touch targets, scrolling, fullscreen and standalone layouts. |
| 6 Interaction and theme | Partially Implemented | Suppress browser tap overlay on interactive elements, retain focus-visible. Device color changes follow system mode until manually overridden. Audit remaining ripples, shadows, legacy palette, per-account appearance and backgrounds. |
| 7 Speech | Partially Implemented | src/speech, scripts/install-speech.mjs and browserFeatures. Optional same-origin verified English/Persian TinyASR pack, worker, manual language, removal, local voice selection. Pending genuine Persian speech quality, video codecs, live dictation, automatic language detection, additional natural voices, memory profiling, optional server and Manager support. No remote speech fallback. |
| 8 PWA | Partially Implemented | Manifest, offline/static caching, install prompt, iOS instructions, badge, background subscription, notification actions and account-aware chat links. Verify delivery through real providers with the app closed and test installed clients. |
| 9 Account setup | Partially Implemented | Upstream auth form geometry only. Existing node selection, registration, recovery and account isolation preserved. Finish upstream login panels, profile/avatar setup and error/loading transitions. |
| 10 Landing | Partially Implemented | ../src/http/landing_page.ts and node_status_script.ts. Responsive 12-column hero, SVG links, staggered entrance, scroll-driven WebGL quad and static reduced-motion fallback. GPU and low-end profiling pending. |
| 11 Documentation | Partially Implemented | Root README, web guide, license notice, current downloads, desktop and phone-width screenshots, navigation/theme GIF from a local node. Native captures and additional media flow GIFs pending. |
| 12 Delivery | Partially Implemented | session.ts and Groups.tsx. Ordered in-memory previews, encrypted queue handoff, receipt races, pagination, reconnect, typing suppression and draft preservation. No new browser DTN radio support. Native typing, long outage, federation, Nearby, SQLCipher upgrade, real calls and manager compatibility still need validation. |
| 13 Performance and consistency | Partially Implemented | RAF viewport updates, bounded six-file/24 MiB cache per vault, worker lifetime and capture cleanup. Main JS about 184 kB gzip. Profile long lists, CPU, low-memory devices, image decoding, motion, typography, empty states and theme coverage. |
| 14 Validation | Partially Implemented | See below. No visual parity, full native or device sign-off. |
| 15 Build and publication | Verified | Build 74 passed the checks below. See [publication status](https://github.com/0800x/Loom/actions/workflows/preview.yml) and [v0.8.3 downloads](https://github.com/0800x/Loom/releases/tag/v0.8.3). |
| 16 Security phase | Pending | 0.8.5 retains protocol migration, FS/PCS, transparency, memory, app lock, SQLCipher, secure storage, auth/server/supply-chain redesign, call encryption and independent relay. No new confirmed critical finding. No security audit performed. |
| 17 Acceptance | Partially Implemented | This is an integration checkpoint. Full parity, stability, regression freedom and migration safety are unverified. |

## Earlier validation during development

- Verified · npm ci in Web and Node, scripts/web-mls.sh with wasm-bindgen 0.2.130, TypeScript, Vite and precompression. Sass emits legacy warnings.
- Verified · 20 Vitest tests including a real temporary Node, encrypted media and recovery. Six Node landing tests passed.
- Verified · Nine Chromium E2E cases with LOOM_SIGNALING_ONLY=1. This covers registration, sessions, encrypted DMs, media and edits, OpenMLS group round trip, call signaling and lock, account isolation, offline retry, RTL focus, mobile back, device theme and draft restoration. The initial group timeout was reproduced and corrected. Reran three affected cases after the speech/cache changes, all passed.
- Verified · Chromium simulated devices produced audio and video WebM, pause/resume, lock and cancellation. Browser screenshots use fictional local accounts.
- Verified · Optional install script verified all three assets. A synthesized English sample went through Chromium recording, Saved Messages and on-device decoding with some word errors. Persian mode initialized. Persian speech accuracy was not tested.
- Blocked · Full WebRTC media connection timed out after answer in two headless Chromium builds. Only loopback available, no ICE candidate observed. Retest on separate routable clients with TURN.
- Verified · scripts/package-node.py linux amd64 built a local development source bundle using unchanged release labels. Checked 478 archive entries including Manager, landing source, built Web and MLS WASM. Optional models excluded. No distribution or deployment.
- Not Tested · Real iOS Safari, Android Chrome, installed PWA, native clients, other architectures, offline upgrades, real calls, production federation and DTN.

- Verified · Retested media, contact/reconnect and mobile flows after the Back changes. The expanded case preserves Persian captions when leaving Crop and drafts when closing preview. A separate local service-worker update test showed the notification and dismissed it without reload. Rebuilt and compared packaged HTML, worker, MLS binary and landing source byte for byte.
- Verified · GitHub run 52536401072 passed Web and contracts at 593940ef. See GitHub Actions for subsequent checks.

## Video trimming in 0.8.3

Adapted Ajaxy/telegram-tt@205684bc643666f9b8897a705d88a4b00aa69532
from src/components/ui/mediaEditor/video/{TrimTimeline.tsx,loopVideoInTrim.ts}
and the timeline rules in src/components/ui/mediaEditor/MediaEditor.module.scss.
The corresponding Web A modules live in web-a/components/ui/mediaEditor/video/
with TrimTimeline.module.scss. In src/components/messenger/, MediaStudio.tsx
and VideoTrim.tsx keep the source file local and load mediabunny@1.66.7 on
export. The resulting file goes through Loom's existing encrypted upload.

- Verified · In Chromium, trimmed a four-second WebM using the keyboard and played the 3.02-second result after sending it to Saved Messages.
- Verified · Production Web build, 22 Vitest tests and two targeted Playwright cases for photo editing, encrypted audio, mobile Back and draft restoration.
- Verified · Linux amd64 source bundle contained 486 entries including Web HTML, MLS WASM and version metadata.

## Release 0.8.3

Client 0.8.3+74, Web 0.8.3, Node 0.10.26, Terminal Manager 0.8.21 and Desktop Node UI 0.8.0+11.
All three workflows used the same revision on main.

- Verified · [Repository checks](https://github.com/0800x/Loom/actions/runs/52588784044)
- Verified · [Signed Android](https://github.com/0800x/Loom/actions/runs/52588784013)
- Verified · [Desktop and Node packages](https://github.com/0800x/Loom/actions/runs/52588784148)

## Post-release maintenance on main

- Verified · [v0.8.3](https://github.com/0800x/Loom/releases/tag/v0.8.3) published with 39 assets. [Publication checks](https://github.com/0800x/Loom/actions/runs/52596278098) passed. Both READMEs now show Web desktop and phone layouts, the player, group history and navigation.
- Implemented · [Installer update](https://github.com/0800x/Loom/commit/d1c1b0804e5b8dd4255324668fdf76f05d1c5ff5) checks Docker health before downloading, reports progress and limits stalled transfers. The Python preview updater streams to disk. Existing installations retain their installed updater until replaced. The original tag is unchanged.
- Verified · Local simulated stopped and healthy Node checks, curl timeout propagation and archive digest acceptance and rejection. A live Docker upgrade remains untested.

### 0.8.5+76 RC — Android three-second voice clips
- [x] Replace detached WebView delayed polling with a main-looper watchdog, classify errors, retry empty short utterances and add bounded local AAC fallback.
- [x] Adapt Telegram Android voice geometry and Web A playback rendering independently. Keep the existing MLS room retirement and upgrade controls.
- [x] Web 0.8.5 build, 67 tests and Chromium Persian model test. Android JS under Chromium recognized human Persian and English WAV + PCM. Chromium alone rejected M4A.
- [x] [RC6 Android 15 WebView](https://github.com/0800x/Loom/actions/runs/53184398662/job/164695248599) recognized human Persian and English M4As. The emulator recorded and decoded AAC and handled cancellation.
- [ ] Check app backgrounding, physical microphone and Android ↔ Web media on devices.
- [x] Updated both README galleries. [Candidate evidence](docs/voice-0.8.5.md) covers device limits, human speech, timeout, fallback and compatibility. Flutter CI passed 100 design, 261 interaction and 16 preview cases with clean analysis. The widget test uses fixture text. Physical font rendering, including the arrow next to A, needs device comparison.
- [x] Repeated local Node suite (192 passed), updater (9), assembly (7), release metadata (10). The 0.10.26 and 0.10.27 test servers returned identical speech files. Checked SHA-256 of all three models inside both Linux offline, Easy and source packages and the Windows Node source bundle.
- [x] [v0.8.5-rc.3](https://github.com/0800x/Loom/releases/tag/v0.8.5-rc.3) from e6dc27e676d9dc1a245fcc1d3c2c88ba631d04ff. [Publication](https://github.com/0800x/Loom/actions/runs/53140691671) verified 40 assets and retained v0.8.4 as Latest. Includes both macOS architectures with ad hoc signatures.
- [x] Signed x86_64 APK upgrade on Android 15 (4075 to 4076) retained the package UID. No real account or message database was used.
- [ ] Defer unrelated polish to 0.8.6. Continue device call interoperability, live key rotation and populated upgrade checks before stable promotion.
