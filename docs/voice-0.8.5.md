# Voice messages in 0.8.5+76

**RC3 Android limitation** — the [API 35 fixture](https://github.com/0800x/Loom/actions/runs/53142243301/job/164562406827) timed out after 40 seconds on the first Persian M4A. The first polling fix alone was insufficient. The following account describes RC3. Main now attaches a noninteractive transparent WebView and bounds each Web Audio decode attempt at eight seconds. The new cold startup budget is 60 seconds including WebView construction.

## A short clip could wait for two minutes

The Android recognizer creates an offscreen WebView and never adds it to a window. The first JavaScript check often runs before WASM and the weights are ready. The old retry used View.postDelayed on that detached view. Android can hold that callback until the view attaches. Dart had a 120-second timeout, but the native poll had no deadline. This is a code-level explanation consistent with the report. There is no trace from the reporting handset.

The new retry runs on the main looper. Each engine owns its pending result, stops its callbacks on close and handles renderer loss. Inline cancellation identifies the clip, so an old bubble cannot cancel a newer clip. A short input of at most 256 KiB has 35 seconds to open, larger ones 115 seconds. Each live push or finish has 30 seconds. These limits start after model download. File size is capped at 24 MiB and decoded duration at five minutes. A short empty result gets one more attempt with quiet PCM at the boundaries. Silence can still produce spurious words.

The local page has no general network or file access. The client verifies the three pinned SHA-256 hashes at installation and checks them again in the WebView. A failed pack check offers reinstallation. The first decoder is Web Audio. If it rejects an AAC recording, the local Android MediaExtractor and MediaCodec fallback reads memory, accepts mono or stereo 16-bit output, and limits fallback PCM to 12 MiB and the decode loop to ten seconds. Long clips can exceed that limit. Decoded PCM, audio and text exist in application memory. Locking or cancelling cannot guarantee erasure from a compromised device.

## Choosing a node

| Distribution | Behavior |
| --- | --- |
| Node 0.10.26 with a prebuilt speech pack | Same model hashes as 0.10.27. Local requests to the tagged 0.8.4 server returned all three files byte-for-byte. |
| Node 0.10.26 without the pack | The earlier Dockerfile did not enable bundling by default. Repeating the requests without the pack returned three HTTP 404 responses. |
| Node 0.10.27 | Docker sets LOOM_BUNDLE_SPEECH=1 by default. Desktop and Node packages request the same verified assets. An operator can still omit them. |

Enable the web client, serve it over trusted HTTPS and forward /web/speech/ without authentication redirects, HTML rewrites or automatic unpacking of .gz files. Check asr.wasm, silero_vad.onnx.gz and en-fa.tzf.gz against the [manifest](../services/loom_server/web/src/speech/assets.json). For a source build, run `node scripts/install-speech.mjs` in services/loom_server/web before `npm run build`. For offline packaging, supply the verified files in public/speech before the build. Upgrade the node to get the new embedded Web UI. The installed Flutter UI requires an app update.

Android offers original model hosts as an explicit download choice. They can learn the requesting device's address. Recognition itself runs locally. A node serving Web supplies executable code, so a malicious host can compromise a browser session. Check Android System WebView if initialization fails. Retry a different recording if decode fails. No codec or model failure enables cloud transcription.

## Component sources and differences

- Flutter adapts [ChatMessageCell](https://github.com/DrKLO/Telegram/blob/6121048fa20114a8a44534ffad0758a5587be63d/TMessagesProj/src/main/java/org/telegram/ui/Cells/ChatMessageCell.java), [SeekBarWaveform](https://github.com/DrKLO/Telegram/blob/6121048fa20114a8a44534ffad0758a5587be63d/TMessagesProj/src/main/java/org/telegram/ui/Components/SeekBarWaveform.java) and the adjacent TranscribeButton interaction. Copyright Nikolai Kudashov, 2013–2018 and Telegram Android contributors, GPL-2.0-or-later. Loom maps normalized amplitudes onto the 3 dp pitch and 2 dp strokes, uses a 44 dp play disc and retains a larger touch target around the compact transcription control. The old 72 dp minimum and extra vertical playback margin are gone. The controls and receipt order remain left-to-right in a Persian chat.
- Web adapts [waveform.ts](https://github.com/Ajaxy/telegram-tt/blob/5ccf8da8192c3013ef64609d4624dc94b33a3c6a/src/components/common/helpers/waveform.ts) and [Audio.scss](https://github.com/Ajaxy/telegram-tt/blob/5ccf8da8192c3013ef64609d4624dc94b33a3c6a/src/components/common/Audio.scss). Alexander Zinchuk and Telegram Web A contributors, GPL-3.0-or-later. DOM bars use peak normalization, 23 px height, 2 px minimum and half opacity for the unplayed range. Spacing adapts to the available width. Both adaptations ship under the [Loom GPL](../LICENSE) and use Loom messages and playback.

## Reproduction and limits

The Android asset ran in Chromium with the production page CSP and locally intercepted fixture requests. Human [Persian speech](https://commons.wikimedia.org/wiki/File:Fa-%D8%B3%D9%84%D8%A7%D9%85.ogg) returned “سلام” in WAV and streaming PCM. The [English sample](https://github.com/Uberi/speech_recognition/blob/master/examples/english.wav) returned “One, two, three.” and “123.” respectively. Deliberately invalid audio and model bytes produced separate decode and pack errors. This Chromium build rejected AAC without a native decoder. The Web test used Playwright's file-fed microphone and the actual model, including cache eviction and repair. These short samples do not measure recognition accuracy.

[Android test](https://github.com/0800x/Loom/actions/runs/53138316687) · [Checks](https://github.com/0800x/Loom/actions/runs/53138316695) · [Signed APK pipeline](https://github.com/0800x/Loom/actions/runs/53138316661) · [Packages](https://github.com/0800x/Loom/actions/runs/53138316746)

Physical microphone capture, the original handset and Android ↔ Web encrypted calls still require device evidence. Keep the stable channel on 0.8.4. See the [security review](security-0.8.5.md) for separate call membership and upgrade gates.

## Candidate binary checks

For e6dc27e, [CI checked all three APK signer digests](https://github.com/0800x/Loom/actions/runs/53138316661/job/164554295448) against the existing approved certificate. Each downloaded APK matched its SHA-256 manifest, and its assets/tinyasr.js matched this revision. Signer continuity does not test a populated Android upgrade. The Linux arm64 and amd64 offline ZIPs, Easy archives and source bundles, and the Windows Node source bundle each contained all three files with matching hashes.

| APK | SHA-256 |
| --- | --- |
| arm64-v8a | ba0b25c42b64416e20e93d27effef3f09fda0b63f87ef1e84a463a1533f5c5d6 |
| armeabi-v7a | 5cc40011d1c95a629e7bd1ca44cffda882360a579cea8f757bc4ec2b3ca8ee18 |
| x86_64 | 215a90d56cf85717a01b7514ba2f96021fff024d8745a9f75b39d08c3b5a5008 |

### Published APK upgrade

On an Android 15 x86_64 emulator, the [signed upgrade job](https://github.com/0800x/Loom/actions/runs/53141100041/job/164558805356) downloaded both public APKs, verified the pinned hashes, launched 0.8.4 (4075), installed 0.8.5 (4076) with adb install -r and launched it with the same package UID. The device had no populated account. This did not test message history, database recovery or physical ARM hardware.
