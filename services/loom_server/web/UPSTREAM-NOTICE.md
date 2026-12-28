# Upstream provenance and license notice

## Source

The Loom Web client user interface is a native React/TypeScript port whose UI/UX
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

- **No Telegram runtime or protocol code is included or executed.** GramJS, MTProto,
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
`GPL-3.0-or-later`. Combining a `GPL-3.0-only` project with `GPL-3.0-or-later` code is
permitted under GPLv3 section 13 ("Use with the GNU Affero General Public License" /
license upgrade path: GPL-3.0-or-later material may be used under GPL-3.0 terms).

- Original telegram-tt-derived UI concepts, icon font and geometry tokens retain their
  upstream copyright notices and remain licensed under **GPL-3.0-or-later**. Loom does
  not relicense upstream material.
- Original Loom-authored code (server integration, Loom crypto/protocol implementation,
  session management and Loom-specific components) remains **GPL-3.0-only**.
- The combined Loom Web client as distributed with Loom is conveyed under
  **GPL-3.0-only**, retaining all upstream notices.

See also the machine-generated `THIRD_PARTY_NOTICES.md` at the repository root.

The glass-light-dark, glass-light-shadows and glass-surface mixins in
`src/styles/_islands.scss` derive from upstream `src/styles/_mixins.scss` at
the commit above (GPL-3.0-or-later). Layout and playback controls adapt
`src/components/main/Main.scss`, `middle/panes/AudioPlayer.module.scss`,
`common/Audio.scss` and `ui/mediaEditor/MediaEditor.module.scss` for React
and Loom sessions. The Telegram protocol and Teact runtime are not used.
