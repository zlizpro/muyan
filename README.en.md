# Muyan (幕演) — Markdown Presentations for macOS

A **local-first macOS presentation app** with a built-in Markdown editor, live Reveal.js preview, an integrated presenter console, and a directly operable audience window. Pure Swift, zero Node, zero browser dependency — all assets are bundled, so it works completely offline from first launch.

> Current version: **v0.4.0** · macOS 14+ · Apple Silicon (arm64)

[简体中文 README](README.md)

> **Built with Hermes Agent + DeepSeek Flash.** This project is developed with the AI coding tools **Hermes** and **deepseek-flash**. Contributions are very welcome — feel free to open issues or pull requests to add features and improve the app!

## Features

### Writing & live preview
- Built-in Markdown editor: line numbers, syntax highlight, cursor-synced preview, autosave, external-change conflict banner
- Outline sidebar, library search (⌘⇧F), new-deck sheet with live template/theme/transition preview
- Slash commands `/`, table Tab navigation/formatting, code-fence auto-close, typewriter mode
- Right-click selected text → **Reveal as Fragment** with 10 effects

### Reveal.js 4.3.1 presentation features (all bundled offline)
- 11 Reveal themes, 6 slide transitions, importable custom CSS themes
- Fragments + 9 effects (fade up/down, slide from left/right, zoom in, grow, strike, highlight red, fade out)
- **Auto-Animate** (`data-auto-animate`, valueless boolean attributes supported)
- **Vertical sub-slides** with `--`, kept in sync with outline/HUD/audience/export
- Step-by-step code line highlighting via `data-line-numbers="1-2|3|4"`
- KaTeX math, Mermaid diagrams, highlight.js code highlighting
- Per-slide meta via `<!-- .slide: ... -->`: transition, background color/image/video/iframe, background transition, auto-advance (`data-autoslide`)
- Deck-wide auto-advance (`autoSlide`)
- Reveal Search plugin (⌃⇧F)
- Overview mode (O), Zoom plugin (Alt+click)
- PNG per-slide export and PDF export (vertical slides included)

### Integrated presenter console (the only presenter UI)
- The editor window *is* the presenter console: outline + Markdown source, center preview, right HUD
- HUD tool row with four large equal buttons: **Overview / Ink / Laser / Blackout** (icon + label + active state)
- Page number, timer (pause / reset / target duration with red overtime), editable speaker notes, next-slide thumbnail, prev/next/end controls
- **Audience blackout (B)**: only the audience window turns black while the presenter preview/HUD stays visible; navigation, keyboard, ink and laser are frozen during blackout; restore returns to the exact slide/fragment
- **Laser pointer (L)**: fading trail, mirrored to the audience window
- **Ink annotation (P)**: draw directly on the preview while presenting, mirrored to the audience window
  - Brushes: **Pen** (solid round) and **Highlighter** (translucent, 3× width)
  - 7 colors × 3 widths (thin/medium/thick), per-stroke style memory
  - Contextual brush bar in the HUD: brush picker, Undo (Z), Clear Page
  - Clear All Annotations from the View menu
  - Annotations are per-slide (never bleed into other slides) and are **auto-saved** to a sidecar file `<deck>.muyan-ink.json` next to the Markdown file (the `.md` itself is never modified); they restore automatically the next time you present
  - View → Annotation Files: export current slide with ink as PNG, export/import annotation JSON

### Audience window
- Single display: 16:9 floating window in the top-right corner (never covers the editor)
- Multiple displays: borderless fullscreen on the external screen, hot-plug aware, movable to a chosen display/desktop
- **Directly operable**: left click / tap = next, right click = previous; arrow keys, Space, PageUp/PageDown, Home/End; all input is forwarded to the main presenter so editor, HUD and audience stay perfectly in sync

### Other
- Simplified Chinese / English UI (follows system language, can be overridden)
- Light/dark appearance, configurable editor font size/line height
- Folder-level FSEvents watching, autosave, conflict banner

## Tech stack

| Layer | Technology |
|---|---|
| Language / build | Swift 6, SwiftPM, macOS 14+, arm64 |
| UI | AppKit (NSWindow / NSTextView / NSToolbar) + WKWebView |
| Slide runtime | Reveal.js 4.3.1 (vendored offline; highlight / math / notes / zoom / search plugins) |
| Markdown | cmark-gfm (`swift-cmark-gfm`) + Yams (YAML frontmatter) |
| Math / diagrams | KaTeX 0.16.11, Mermaid 10.9.1, highlight.js |
| System integration | FSEvents C shim; SkyLight private APIs via dlsym (desktop/display moves, graceful fallback) |
| Distribution | SwiftPM release binary + hand-built `.app` bundle + ad-hoc code signature + DMG (hdiutil UDZO) |
| AI development tools | **Hermes Agent + DeepSeek Flash (deepseek-flash)** |

The app makes **no network requests at runtime** (except background iframes explicitly added by the deck author).

## Install (DMG)

1. Download `Muyan-0.4.0-arm64.dmg` from [Releases](https://github.com/zlizpro/muyan/releases)
2. Open the DMG and drag **Muyan.app** into **Applications**
3. If Gatekeeper blocks the first launch (the app is ad-hoc signed and not notarized), right-click **Muyan.app → Open** in Applications, or run:

```bash
xattr -dr com.apple.quarantine /Applications/Muyan.app
```

## Build from source / package

Requirements: macOS 14+, Apple Silicon, Xcode Command Line Tools (Swift 6).

```bash
swift run                        # development run
swift test                       # unit tests (18)
bash Scripts/build_app.sh        # release build + .app + ad-hoc sign + install to /Applications
bash Scripts/make_dmg.sh         # same + build & verify build/Muyan-0.4.0-arm64.dmg
```

## Keyboard shortcuts

| Key | Action |
|---|---|
| ⌘N / ⌘O / ⌘S | New / Open / Save |
| ⌘, | Settings |
| ⌘⏎ | Start / end presentation (integrated presenter UI) |
| Esc | End presentation; exits local fullscreen audience first |
| ⌘0 | Show editor window |
| ⌘\\ | Toggle split view |
| ⌘. | Focus preview |
| ⌘⇧F | Library search |
| ⌃⇧F | Search slides (Reveal Search) |
| O | Overview |
| B | Audience blackout / restore (navigation frozen while black) |
| L | Laser pointer (while presenting) |
| P | Ink annotation (while presenting) |
| Z | Undo last stroke (while presenting) |
| Arrows / Space / PageUp / PageDown | Navigate during presentation |
| Audience window: left / right click | Next / previous |

## Contributing

Contributions of all kinds are welcome — bug reports, feature ideas, documentation fixes, UI polish, tests, and pull requests. This is an open-source project developed with **Hermes + DeepSeek Flash**, and we'd love to see friends who are interested join in to add new features and improve Muyan together.

1. Fork the repo and create a feature branch
2. Run `swift test` before opening a PR
3. Open an issue to discuss larger changes first
4. By contributing you agree your changes are licensed under the project's MIT License

## License

- Project code: **MIT License**, see [LICENSE](LICENSE) (Copyright © 2026 zlizpro)
- Bundled third-party components keep their own licenses (Reveal.js / KaTeX / Mermaid: MIT; highlight.js: BSD-3-Clause; cmark-gfm: BSD-2-Clause; Yams: MIT, etc.) — see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)

## Known limitations

- macOS 14+ / Apple Silicon (arm64) only
- Ad-hoc signed, not notarized (first launch needs right-click → Open)
- No multi-device multiplex; background iframes require network access
