# Upstream provenance and license notice

## Source

The Loom Web client uses Teact and React. Its original UI/UX
foundation, visual geometry and icon assets derive from **Telegram Web (telegram-t /
telegram-tt)**:

- Upstream repository: `https://github.com/Ajaxy/telegram-tt`
- Exact upstream commit: `205684bc643666f9b8897a705d88a4b00aa69532` (package `telegram-t` version `13.0.8`)
- Upstream author: Alexander Zinchuk (`alexander@zinchuk.com`) and telegram-tt contributors
- Upstream declared license in `package.json`: **GPL-3.0-or-later**
- Upstream license text: GPL Version 3 (identical verbatim license text to Loom's root
  `LICENSE`, preserved additionally at `third_party/telegram-tt-notice/LICENSE`).

## Derived upstream assets and concepts

| Path in `services/loom_server/web/` | Origin | License |
| --- | --- | --- |
| `src/assets/icons.woff2`, `src/styles/icons.scss` (482 glyph codepoints) | `Ajaxy/telegram-tt` icon font and `$icons-map` codepoint map | GPL-3.0-or-later (Alexander Zinchuk / telegram-tt contributors) |
| `src/assets/pattern.svg` | `Ajaxy/telegram-tt` chat wallpaper pattern | GPL-3.0-or-later (upstream asset); see provenance note below |
| `src/assets/fonts/roboto.css` and bundled `.woff2` font files | Bundled with `Ajaxy/telegram-tt` (`src/assets/fonts/`); Roboto font family | Roboto fonts are licensed under the Apache License 2.0 (`third_party/roboto-font-notice/LICENSE`); stylesheet integration derived from telegram-tt |
| Message bubble radius (`0.9375rem` / `0.375rem`), inline inset (`0.5rem`), header height (`3.75rem`), `cubic-bezier(0.33, 1, 0.68, 1)` easing and three-column chat layout concepts | Geometry tokens from telegram-tt `src/styles/_variables.scss` | GPL-3.0-or-later (UI/UX layout concept port) |

## What was removed or replaced

- **Telegram transport and authentication are excluded.** GramJS, MTProto,
  Telegram DC IPs, Telegram `api_id` / `api_hash`, Telegram Web K / Z server endpoints,
  and Telegram login flows were **not** ported.
- No Telegram logos, app names in the UI, or Telegram network requests exist. The built
  `dist/` bundle is verified by grep to contain zero `telegram`, `mtproto` or `gramjs`
  strings and is tested in Chromium to make requests **only** to its own Loom Node origin.
- All messaging, authentication, device key bundles, encrypted file storage, realtime
  synchronization and device linking implement Loom Node's native protocols
  (`Loom-Direct-v1`, `loom-self-message-v1`, `loom.media.v1`, `loom-device-link-v2`,
  `Loom-Device-Request-v1`).

## License compatibility

Loom is `GPL-3.0-only` (see root `LICENSE`). Telegram Web (`telegram-tt`) is
`GPL-3.0-or-later`.

- Original telegram-tt-derived UI concepts, icon font and geometry tokens retain their
  upstream copyright notices and remain licensed under **GPL-3.0-or-later**. Loom does
  not relicense upstream material.
- Original Loom-authored code (server integration, Loom crypto/protocol implementation,
  session management and Loom-specific components) remains **GPL-3.0-only**.
- The combined Loom Web client as distributed with Loom is conveyed under
  **GPL-3.0-only**, retaining all upstream notices.

See also the machine-generated `THIRD_PARTY_NOTICES.md` at the repository root.

Layout and playback controls adapt
`src/components/main/Main.scss`, `middle/panes/AudioPlayer.module.scss`,
`common/Audio.scss` and `ui/mediaEditor/MediaEditor.module.scss` for React
and Loom sessions. These older adaptations predate the Teact integration.

## Teact integration (2026-12-29)

The source under `web-a/` is derived from [Ajaxy/telegram-tt at 5ccf8da](https://github.com/Ajaxy/telegram-tt/tree/5ccf8da8192c3013ef64609d4624dc94b33a3c6a/src)
by Alexander Zinchuk and telegram-tt contributors, GPL-3.0-or-later.
Paths mirror upstream `src/`. Loom modifications on this date include the following.

- Teact DOM, FasterDOM, hooks and scheduling utilities run locally. JSX types,
  error handling, build flags and motion preferences use the Loom environment.
- ChatList and Chat are rewritten for Loom rows. ListItem, Chat and metadata
  styles, RippleEffect, TabList and ChatFolderTabList implement list and tab behavior.
  Telegram-specific folder actions, emoji and cloud lookups are omitted.
- TextFormatter maps Web A's toolbar groups to Loom's message syntax. VoiceLevelBars
  consumes the local recording stream. Switcher and RangeSlider use accessible labels.
- Photo adjustments use the original WebGL2 shaders, curves and uniform mapping,
  with a reduced document type. DrawPanel, the five tool illustrations and
  drawActions render strokes into a separate layer. Loom handles file export and encryption.
- ColumnResize uses the handle from MiddleColumn and the useResize hook. The
  shared glass surfaces import upstream styles/_mixins.scss directly.

`Loom.tsx`, `model.ts` and `loom.scss` are integration code. To compare a module,
check out the pinned upstream commit, then diff its `src/<path>` against
`web-a/<path>`. No upstream checkout or online source download is required to build.

## History, calls, settings and playback

From the same pinned 5ccf8da revision, the group call panel and participants,
sender stack, SettingsMain, ChatThemesPicker and AudioPlayer use upstream SCSS
modules. The theme tokens are from styles/themes.json. The message grouping,
sender container, player and theme picker adapt Web A's layout and interactions
to React and the Loom data model. GroupRoom uses Loom authorization and LiveKit.
The theme presets are local. Neither Telegram RPC nor its account storage runs here.

## Web 0.8.3 work on main

The following changes use the existing GPL Web A licensing and attribution above.
Paths on the left are relative to Ajaxy/telegram-tt, destinations are relative to this web package.

| Source revision and path | Destination and adaptation |
| --- | --- |
| 205684bc643666f9b8897a705d88a4b00aa69532 · src/hooks/useHistoryBack.ts | web-a/hooks/useHistoryBack.ts · React layout effects and Loom navigation callbacks |
| Same · src/util/windowSize.ts | web-a/util/windowSize.ts · viewport calculations with Android visual viewport and animation frame scheduling |
| Same · src/components/ui/SearchInput.tsx and SearchInput.scss | web-a/components/ui/SearchInput.* · React input, Loom icons, composition guard and local results |
| Same · src/components/auth/Auth.scss | web-a/components/auth/Auth.scss · form geometry only. Loom supplies its own logo and login flow |
| 5ccf8da8192c3013ef64609d4624dc94b33a3c6a · src/components/middle/composer/{RoundVideoRecorder,VoiceRecordBar}.{tsx,module.scss} and src/util/dates/duration.ts | web-a/components/middle/composer/ · capture controls and duration formatting hosted by Recorder.tsx |
| Same · src/util/{voiceRecording/liveWaveformRenderer,videoRecording/videoRecording}.ts | web-a/util/ · shared capture stream and camera constraints |
| Same · src/components/middle/panes/PlayerSeekLine.{tsx,module.scss}, src/util/mediaSession.ts | web-a/ matching paths · player actions bound to Loom tracks |
| Same · src/components/ui/mediaEditor/hooks/useEditHistory.ts | web-a/components/ui/mediaEditor/hooks/useEditHistory.ts · editor history only |

## Optional speech pack

The file decoder in src/speech/worker.ts adapts the single-threaded WebAssembly example
from dkaraush/tinyasr web/index.html at ded454fb883c967cbb970a866170ada4b7f85fc9.
Loom adds local verification, a worker per job and browser cache management.
The optional runtime and English–Persian model are supplied under Apache-2.0
(see public/TinyASR-LICENSE.txt). Model source is TelegramMessenger/TinyASR
at 72d3693c9cebc8e41cdcf687e4d3c7f7dab0c92e. This integration does not contact
the reference web demo. See src/speech/assets.json for the pinned files.

### Video trimming

Ajaxy/telegram-tt at 205684bc643666f9b8897a705d88a4b00aa69532, under the Web A terms above.

- src/components/ui/mediaEditor/video/TrimTimeline.tsx and loopVideoInTrim.ts → web-a/components/ui/mediaEditor/video/. React refs, request scheduling, localized labels, trim handles and file playback replace the global state bindings. Cover selection is omitted.
- src/components/ui/mediaEditor/MediaEditor.module.scss → video/TrimTimeline.module.scss in that directory. Only the timeline rules are used.
- src/components/messenger/VideoTrim.tsx supplies local thumbnails and loads Mediabunny 1.66.7 on export. Its version matches the pinned Web A package. See https://github.com/Vanilagy/mediabunny for source and license.

## 0.8.4 recording review, attachments and viewer

Source · [Ajaxy/telegram-tt at 205684bc643666f9b8897a705d88a4b00aa69532](https://github.com/Ajaxy/telegram-tt/tree/205684bc643666f9b8897a705d88a4b00aa69532/src/components), under the Web A terms above.

- middle/composer/VoiceRecordBar.tsx → web-a/components/middle/composer/VoiceRecordBar.tsx and src/components/messenger/RecordingReview.tsx. Capture peaks, replay progress and seek through the existing Web A canvas renderer. Loom owns the File, duration, cancellation and send callback.
- middle/composer/AttachmentModal.tsx and AttachmentModalItem.tsx → web-a/components/middle/composer/AttachmentModalItem.tsx. The selection strip adapts preview and indexed removal to local files. The protocol sends separate encrypted messages.
- mediaViewer/MediaViewerSlides.tsx → web-a/components/mediaViewer/MediaViewerSlides.tsx. The React adapter uses pointer capture, viewport-relative pan bounds, pinch and double-tap scaling and slide thresholds. MediaAttachment resolves available images in the active Loom conversation.

## Optional read aloud

[eSpeak NG](https://github.com/espeak-ng/espeak-ng) via [espeak-ng.js](https://github.com/ianmarmour/espeak-ng.js), npm espeak-ng 1.0.2 (GPL-3.0-or-later). The distribution provides the JavaScript loader and WASM with voice data. See the [package source and build instructions](https://github.com/ianmarmour/espeak-ng.js#building) and [GPLv3](../../../LICENSE). The adapter in src/speech/synthesis.worker.ts verifies the WASM hash, requests WAV output in the worker's memory filesystem and transfers samples to Web Audio. No speech service or Telegram endpoint is involved.

### Mobile navigation and player in 0.8.4

The following adaptations use Ajaxy/telegram-tt at commit
`205684bc643666f9b8897a705d88a4b00aa69532` (GPL-3.0-or-later).

- `src/components/main/Main.scss` → `web-a/components/main/MainMobile.scss`. Loom's visual viewport, route classes and reduced-motion preferences drive the mobile column layout.
- `src/components/left/main/ChatFolders.tsx` and `LeftMain.scss` → `web-a/components/left/main/ChatFolders.tsx` and `ChatFolders.scss`. React supplies swipe navigation, scroll restoration and transitions around the Teact folder tabs and chat list.
- `src/components/middle/panes/AudioPlayer.tsx` → `src/components/messenger/Player.tsx`. Separate shuffle, repeat-list and repeat-song actions drive Loom's local playback order. Playback bookmarks and camera handoff are Loom implementations.

### Voice recording and dictation in 0.8.4

Ajaxy/telegram-tt at `205684bc643666f9b8897a705d88a4b00aa69532` (GPL-3.0-or-later)
provides the following code under `web-a/`.

- `src/util/speech/speechAudio.ts` and `src/util/voiceRecording/recorderWorklet.js` capture and resample a local audio track.
- `src/components/middle/composer/VoiceTranscription.tsx`, its SCSS module and `src/util/speech/liveTranscription.ts` supply the field, halo, language controls and buffered streaming pattern. React and the local TinyASR worker replace Teact state, network services, language detection and rewrite actions. The user picks Persian or English.
- Loom uses pointer capture to switch modes on a short tap and record on a hold. Keyboard controls use V to switch and Enter or Space to start and finish.

### Symbols and group creation in 0.8.4

The React adaptations follow Ajaxy/telegram-tt at `205684bc643666f9b8897a705d88a4b00aa69532` (GPL-3.0-or-later).

- `src/components/left/newChat/NewChatStep1.tsx`, `NewChatStep2.tsx` and `NewChat.scss` supply the left-column member picker, title, member review and floating action. Contact resolution and creation use Loom MLS.
- `src/components/ui/ResponsiveHoverButton.tsx` and `src/components/middle/composer/{SymbolMenuButton,SymbolMenuFooter,EmojiCategoryPill}.tsx` supply pointer activation, category strip and tab actions. The layout uses `SymbolMenu.scss`, `EmojiPicker.scss` and `GifPicker.module.scss`. Loom provides a local emoji subset and encrypted GIF attachment bookmarks. It does not query Telegram for GIFs or sticker packs.

## Photo album geometry

The GPL-3.0-or-later Web A revision pinned above supplies
`src/components/middle/message/helpers/calculateAlbumLayout.ts`. The copy
under `web-a/components/middle/message/helpers/` keeps the layout algorithm
and replaces the dimensions type and clamp imports with local definitions.
The Loom adapter in `web-a/components/middle/message/Album.tsx` uses the
normalized rectangles as in upstream `src/components/middle/message/Album.tsx`.
It groups consecutive decrypted attachments and retains Loom message actions,
sender boundaries and search anchors. Captioned and mixed albums use stacked rows.

### Web A layer controls in 0.8.5

Adapted the selection boxes, delete and transform handles, polar drag math and
snap guides from Ajaxy/telegram-tt at 205684bc643666f9b8897a705d88a4b00aa69532,
`src/components/ui/mediaEditor/canvas/LayersOverlay.tsx` (Alexander Zinchuk
and telegram-tt contributors, GPL-3.0-or-later). Loom's counterpart in
`web-a/components/ui/mediaEditor/canvas/` uses React, ResizeObserver and the
pointer capture and undo history in `src/components/messenger/MediaStudio.tsx`.

### Round video message playback

Adapted `src/components/middle/message/RoundVideo.{tsx,scss}` and
`src/components/middle/hooks/useRoundVideoSeek.ts` from Ajaxy/telegram-tt
at 205684bc643666f9b8897a705d88a4b00aa69532 (Alexander Zinchuk and telegram-tt
contributors, GPL-3.0-or-later) under `web-a/components/middle/`. The Loom
version uses React, local decrypted blob URLs, recording duration metadata
and the browser media element in place of Telegram's media pool.

### Contact directory

The contact list and floating add control in `web-a/components/left/main/ContactList.tsx`
and `ContactList.scss` adapt upstream `src/components/left/main/ContactList.tsx`,
`src/components/ui/FloatingActionButton.tsx` and its stylesheet at the revision
above. Copyright Alexander Zinchuk and telegram-tt contributors, GPL-3.0-or-later.
Loom uses local contacts, its own address resolver, alphabetical grouping and
keyboard navigation. Telegram presence, stories and API calls are excluded.
