# Voice messages in 0.8.5+76

## Android startup and the three-second recording

RC3 [timed out after 40 seconds](https://github.com/0800x/Loom/actions/runs/53142243301/job/164562406827). Moving retries from a detached View to the main looper alone was insufficient. [Stage tracing](https://github.com/0800x/Loom/actions/runs/53143925634/job/164567698030) located the stall before model loading. The [next test](https://github.com/0800x/Loom/actions/runs/53176344323/job/164672165726) found that the expected local document marker was missing.

RC4 attaches a noninteractive transparent WebView. It serves the exact local HTTPS document from memory via shouldInterceptRequest, validates the origin and marker and starts bundled code explicitly. Unrecognized requests receive an error. Debug traces contain stage names without transcripts. A [debug APK on Android 15 x86_64](https://github.com/0800x/Loom/actions/runs/53178616219/job/164676947069) recognized the three-second Persian M4A in 10.534 seconds and the English M4A in 3.928 seconds. The emulator recorded and decoded three seconds of AAC and cancellation returned the expected error. The emulator ran without host audio. Recognition used human speech fixtures and keyword assertions. These timings include initialization and are not physical phone benchmarks.

The native startup deadline is 60 seconds for live input and clips up to 256 KiB, 115 seconds for larger clips. Each Web Audio decode attempt has eight seconds and live push or finish has 30 seconds. These limits start after model download. Clip size is capped at 24 MiB and decoded duration at five minutes. A short empty result gets one retry with quiet PCM at its boundaries. Silence can still produce spurious words.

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

Physical microphone capture, the original handset and Android ↔ Web encrypted calls still require device evidence. The [0.8.5 public release](https://github.com/0800x/Loom/releases/tag/v0.8.5) uses the RC6 binaries. See the [security review](security-0.8.5.md) for separate call membership and upgrade gates.

## RC6 validation

On [604e225](https://github.com/0800x/Loom/commit/604e225e4fa48f20cb3b41bfffaf8dd7d94080a4), the [Android 15 WebView test](https://github.com/0800x/Loom/actions/runs/53184398662/job/164695248599) recognized the three-second Persian M4A in 7.803 seconds including cold startup and the English M4A in 2.875 seconds. Both used recorded human speech with keyword assertions. The emulator recorded AAC and processed its output in 1.629 seconds. Cancellation passed. Host audio was disabled, so this run covers the recorder and decoder without testing a physical microphone.

[Android signing](https://github.com/0800x/Loom/actions/runs/53184398701/job/164698993428) verified the approved signer for all three architectures. [Desktop and Node packaging](https://github.com/0800x/Loom/actions/runs/53184398700) passed after retrying Windows dependency installation. See the [repository checks](https://github.com/0800x/Loom/actions/runs/53184398659) and [publication checks](https://github.com/0800x/Loom/actions/runs/53213728313) for package and speech asset verification.

## RC5 validation

The [RC5 source](https://github.com/0800x/Loom/commit/4a442767630c4d416d6edada9ea3fd71267416c3) includes the group video receiver retry. On that exact revision the [Android 15 emulator](https://github.com/0800x/Loom/actions/runs/53182135711/job/164688054605) passed the short Persian M4A (12.034 s including cold startup), English M4A (5.199 s), AAC recorder output (2.124 s) and cancellation checks. The input files used human speech, and the test required recognized keywords. The recorder test used a virtual input with host audio disabled. No physical microphone or ARM device was attached.

[Android signing](https://github.com/0800x/Loom/actions/runs/53182135756/job/164691489475) · [Web tests](https://github.com/0800x/Loom/actions/runs/53182135799/job/164688164903) · [Flutter renders](https://github.com/0800x/Loom/actions/runs/53182135799/job/164688164920) · [Desktop and Node packages](https://github.com/0800x/Loom/actions/runs/53182135724)

## RC4 validation

On [a85ae5b](https://github.com/0800x/Loom/commit/a85ae5b5a20aa55b013bb022fcd0078662cbf3e7), the [Android 15 test](https://github.com/0800x/Loom/actions/runs/53180010258/job/164681348594) repeated the fixture checks successfully. Cold Persian recognition took 12.315 seconds, English 3.527 seconds and decoding the emulator recorder output took 2.302 seconds including model initialization. Initial model loading remains noticeable. The test uses the Flutter method channel through a debug entry point. The virtual recorder has no physical audio input.

[Android signing](https://github.com/0800x/Loom/actions/runs/53180010364/job/164685043098) verified all three ABIs against the approved signer. [Repository checks](https://github.com/0800x/Loom/actions/runs/53180010336) include the Flutter voice renders and Web regression tests. [Desktop and Node](https://github.com/0800x/Loom/actions/runs/53180010310) produce the embedded Web client with the Node packages.

## Historical RC3 binary checks

For e6dc27e, [CI checked all three APK signer digests](https://github.com/0800x/Loom/actions/runs/53138316661/job/164554295448) against the existing approved certificate. Each downloaded APK matched its SHA-256 manifest, and its assets/tinyasr.js matched this revision. Signer continuity does not test a populated Android upgrade. The Linux arm64 and amd64 offline ZIPs, Easy archives and source bundles, and the Windows Node source bundle each contained all three files with matching hashes.

| APK | SHA-256 |
| --- | --- |
| arm64-v8a | ba0b25c42b64416e20e93d27effef3f09fda0b63f87ef1e84a463a1533f5c5d6 |
| armeabi-v7a | 5cc40011d1c95a629e7bd1ca44cffda882360a579cea8f757bc4ec2b3ca8ee18 |
| x86_64 | 215a90d56cf85717a01b7514ba2f96021fff024d8745a9f75b39d08c3b5a5008 |

### Published RC3 APK upgrade

On an Android 15 x86_64 emulator, the [signed upgrade job](https://github.com/0800x/Loom/actions/runs/53141100041/job/164558805356) downloaded both public APKs, verified the pinned hashes, launched 0.8.4 (4075), installed 0.8.5 (4076) with adb install -r and launched it with the same package UID. The device had no populated account. This did not test message history, database recovery or physical ARM hardware.
