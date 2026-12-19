# Muyan (幕演) — Markdown & PDF Presentations for macOS

A **local-first macOS presentation app** with a built-in Markdown editor, live Reveal.js preview, an integrated presenter console, a directly operable audience window — and **PDF decks presented with the same experience**. Pure Swift, zero Node, zero browser dependency, all assets bundled offline from first launch.

> Current version: **v0.35.1** · macOS 14+ · Apple Silicon (arm64); main keeps receiving new features (see below).

[简体中文 README](README.md)

> **Built with Hermes Agent + DeepSeek Flash.** This project is developed with the AI coding tools **Hermes** and **deepseek-flash**. Contributions are very welcome — feel free to open issues or pull requests to add features and improve the app!

## Features

### What's new in v0.35.1: toolbar fit, grouped actions, completion polish

- Narrow/split toolbar: Command Palette and Deck Settings collapse to icon-only buttons and stay visible from 360pt; tighter compact spacing
- "⋯" is now a grouped popover: Slide actions / Slide properties / Deck & tools; property rows show current values, Delete is red and last, disabled rows greyed out
- Slash completion localization: autoAnimate / arrowMode / codeTheme, code themes, easing, durations, background size/position/repeat all switch between Chinese and English; English directive descriptions no longer fall back to Chinese
- Fix stray slash completion popup lingering on the desktop after the editor window closes, resigns key, or is minimized

### What's new in v0.35.0: Muyan Native Syntax v1 + zero-threshold editing + compatibility cleanup
- **One syntax, two places**: deck-level `muyan:` frontmatter + per-slide leading ` ```muyan ` YAML block; Reveal stays the only runtime backend, legacy Reveal/Marp/Slidev syntax stays as read-only compatibility (UI recommends muyan)
- **Unified model**: `DeckDirectives` / `SlideDirectives` / `DirectiveDiagnostic` / `DirectiveRegistry`; strict validation (unknown keys / invalid enums / wrong types → error, background conflicts → warning)
- **Markdown-first live authoring**: optional directive blocks, blank-line preservation for source mapping, last-valid directive fallback while YAML is mid-edit, no focus/IME interruption; syntax highlight + key/value/nested completions
- **Unified entry points**: slash menu, Insert menu, context menu and cheat sheet all insert/update Muyan directives, background presets and deck config; new built-in "Muyan Native Syntax" template
- **Fixes**: local `paginate: true`, gradient page layer positioning, Marp left+right split backgrounds, scoped CSS `@media/@keyframes`, redundant background attrs, real Auto-Animate morph probe
- **Docs**: `docs/MUYAN_SYNTAX.md`, `docs/DIRECTIVES_UNIFICATION_PLAN.md`, `docs/COMPATIBILITY_MATRIX.md`, `docs/MIGRATION_TO_MUYAN.md`, `docs/AGENTS.md`

### What's new in v0.34.3
- Fixed presenter top-bar color mismatch on the left: added a full-width 64pt backdrop so traffic lights / sidebar button / page pill share the same background as the rest of the presenter bar (refreshes with light/dark)
- Restored the custom sidebar UI (native sidebar plan B reverted)

### What's new in v0.34.2
- macOS-style sidebar toggle (sidebar.left) in both editor header and presenter top bar: freely collapse/expand the sidebar during editing and presentations, with separate persisted state for editor and presenter modes; presenter top-bar button is icon-only 44×44 to match the editor

### What's new in v0.34.1
- HUD right-side visual refresh: equal-width 40pt Ink/Laser segmented row, notes section grouped into a rounded card (header + editor), Layout changed to a fixed-width "Layout ▾" menu (Standard / Notes / Next + Expand/Collapse); bottom action bar now sits directly below the next-slide preview with no large gap

### What's new in v0.34.0
- **Unified directives**: block YAML / Marp directives / Reveal `.slide` meta normalize into one `SlideDirectives` model rendered to Reveal attributes (see `docs/COMPATIBILITY_MATRIX.md`); legacy syntax grouped under Compatibility (Read-only) in the cheat sheet
- **Unified centers**: Export Center (format/range/options adapt to Markdown/PDF), Unified Search (document / presentation / folder), Share Center (remote / LAN / HTML / package), Theme Center (selected-theme swatch preview)
- **Presenter experience**: HUD notes on a dedicated NSTextView (draft commit, save/exit commit, Esc returns to preview); `[click]` / `[click:n]` note markers synced with phone remote highlight; 3 HUD layout presets; same-step `data-fragment-index` entries and step-group counting/preview
- **Semantic syntax & content**: 12 `layout:` presets; code fence attributes `maxHeight/lineNumbers/src/group/title` with tabbed code groups; 22 offline icons `:icon-name:`; global layers `globalTop/globalBottom` with `{{page}}/{{total}}`; block YAML frontmatter; Auto-Animate id/restart, 6 background transitions, 19 fragment effects
- **Phone remote**: configure/pair before the talk starts with a waiting state and Start button; Clicker mode
- **Data & export**: `.muyan` packages for both Markdown and PDF; PDF slide-range export and current-slide PNG; preflight image-alt and missing-notes hints; SettingsStore centralizes typewriter/crossfade with Settings UI
- **Stage state**: unified `StageState` (normal/black/white/frozen/break), white canvas auto-collapses on special states

### Historical updates (v0.11.x)
- **Presenter split choice (v0.11.4)**: Settings → General → Presenter split, or `Presentation → Presenter Split ▸` — choose Side by side or Preview on top / editor below; the vertical layout keeps the slide outline as a full-height left column and the HUD full height on the right, with a draggable persisted divider
- **Auto-freeze while editing (v0.11.5)**: editing source during a talk freezes the audience on the current page; autosave releases the automatic freeze (manual freezes stay); decks are stashed, never pushed live while frozen
- **Editor autocomplete (v0.33.0)**: `/` slash commands work anywhere and filter live by Chinese/English keywords (`/table`, `/code`, ...) with ↑/↓/Enter/Tab/Esc/mouse; automatic frontmatter key/value completion; code-fence language hints; local image/md path completion
- **Menu cleanup (v0.11.3)**: View trimmed to 9 items; new Presentation menu with state-aware Controls / Drawing & Pointer / Audience & Remote / PDF submenus; File owns Export / Import groups
- **Audience desktops (v0.11.2)**: moving the audience to a non-current desktop fills it borderless and keeps Space/fullscreen across hide/show; returning to the current desktop restores the 16:9 window

### PDF presentation
- **Open PDF directly**: header Open button / File menu / command line / drag-in; uses the same integrated presenter console and audience window; **source PDF is read-only** and never rewritten
- **Docked left sidebar**: PDF bookmark outline (indented; falls back to page list when no bookmarks), 360px page thumbnails, titles/page numbers, note dot, auto-highlighted current page and click-to-jump
- **Navigation**: click sidebar or preview to move; ⌃G Go Back toggles current / previously visited page; HUD page-number `▾` menu lists PDF bookmarks + all pages (with "Page Thumbnails…" and "Search PDF…"); View menu opens the **floating thumbnail navigator** (thumbnails + full-text search + next-match cycle)
- **Phone remote extras**: laser pointer touch pad, PDF zoom +/-/1:1, set countdown minutes, freeze toggle.
- **Freeze audience (F)** keeps the audience on the current page while you keep navigating; HUD button and View menu included. **Break countdown** (5/10/15/30/custom) shows a large black countdown on the audience screen; Space/Return/Esc ends it. Display stays awake while presenting; plain shortcuts are disabled while typing in notes/search fields.
- **PDF full-text search**: uses the PDFKit text layer; scanned pages are OCRed on-device via Vision (zh/en, background, cached in `<pdf>.muyan-ocr.json`); case-insensitive, snippets, click result or press Return to jump
- **Per-page notes**: editable HUD notes in PDF mode, auto-saved to `<pdf>.muyan-notes.json`; restored on reopen and after PDF auto-reload
- **PDF auto-reload**: FSEvents watches the file; when the PDF is rebuilt/overwritten, pages are rebuilt while keeping the current page and notes
- **On-demand rendering & cache**: pages are rendered to PNG on demand via the `muyan-pdf://` custom scheme handler with a global NSCache (128MB / 80 images evicting old pages); adaptive resolution for long PDFs (≤60 pages 1600px / 61–150 pages 1200px / >150 pages 1000px); navigator thumbnails and text extraction are lazy
- **Reuses all presentation tools**: audience sync, HUD timer and next-slide thumbnail, blackout B / white screen W, laser L, ink P, white canvas ⌃⇧K, crossfade, phone remote
- **Timer modes**: wall clock + stopwatch/countdown toggle with graded colors (orange ≤5 min, purple ≤1 min, red overtime); **PDF HD zoom** swaps to a 2× page bitmap above 125%; **End of presentation** placeholder on the last slide.
- **Zoom & pan**: ⌘+ / ⌘- / ⌥⌘0 or the preview's `− 100% + 1:1` controls; ⌥/⌘+wheel, trackpad pinch (100–400%), drag to pan when zoomed; ink/links/highlights follow the zoom, audience mirrors it, page changes reset to 100%
- **HUD redesign (v0.10.0, Plan A)**: page stepper + timer card (pause/reset/⋯ menu for mode & target), segmented tools strip (Overview/Ink/Laser), 4-tile audience controls (Freeze/Black/White/Break), contextual ink bar only when ink is active; notes area flexes to fit.\n- **Navigator**: floating thumbnail panel has List/Grid toggle; one field accepts page numbers (Return jumps) or full-text search (OCR/highlights). Grid shows thumbnails, frame steps, note dots and current-page border.\n- **Beamer frames**: consecutive overlay pages are grouped by text containment (≥85%); ⇧→/⇧← (or View menu) jumps by frame and build steps share one note.\n- **PDF Split Notes**: Presentation → PDF → PDF Split Notes selects notes on right/left/top/bottom half; slides are cropped to the slide half at 2x resolution and notes-half text appears in the HUD; links/highlights remap automatically.\n- **Data packages**: File → Export / Import or Settings → Data exports/imports a `.muyan` package (notes + ink + OCR + settings, PDF not included); Stored Document Data lists sidecars in the current folder and cleans up orphans.\n- **Editable ink annotations**: "Export PDF with Editable Ink Annotations…" writes one real PDF `Ink` annotation per stroke (white canvas strokes go on appended white pages); core timer and remote pairing rules now live in the `MuyanCore` SwiftPM target with dedicated tests; CI runs `swift test` + release build on macOS.
- **Export**: ink saved per page to `<pdf>.muyan-ink.json` (PDF untouched); "File → Export → Export Annotated PDF…" keeps the original vector PDF pages and flattens slide ink on top; "Export Annotated PDF (with White Canvas)…" appends pure-white pages with `sNw` strokes after pages that have white-canvas ink; "Export Current Slide (with ink) as PNG…" works too

### Writing & live preview
- Built-in Markdown editor: line numbers, syntax highlight, cursor-synced preview, autosave, external-change conflict banner
- **Preview mode keeps the outline sidebar** (Markdown source pane hidden); clicking outline items jumps the preview
- Outline sidebar, library search (⌘⇧F), new-deck sheet with live template/theme/transition preview
- Slash commands `/`, table Tab navigation/formatting, code-fence auto-close, typewriter mode
- Right-click selected text → **Reveal as Fragment** with 19 effects
- Header bar: New / Open / file name & path / Edit·Split·Preview / ☾ / ✦ / ▶ Present (PDF mode hides Markdown-only controls and shows a "Thumbnails" button instead)

### Reveal.js 4.3.1 presentation features (all bundled offline)
- 11 Reveal themes, 6 slide transitions, importable custom CSS themes
- **Crossfade**: Presentation menu "Crossfade Slides (0.4s)" applies `fade` to Markdown and PDF decks
- Fragments + 19 effects (fade up/down, slide from left/right, zoom in, grow, strike, highlight red, fade out, etc.)
- **Auto-Animate** (`data-auto-animate`, valueless boolean attributes supported)
- **Vertical sub-slides** with `--`, kept in sync with outline/HUD/audience/export
- Step-by-step code line highlighting via `data-line-numbers="1-2|3|4"`
- KaTeX math, Mermaid diagrams, highlight.js code highlighting
- Per-slide meta via `<!-- .slide: ... -->`: transition, background color/image/video/iframe, background transition, auto-advance (`data-autoslide`)
- Deck-wide auto-advance (`autoSlide`)
- Reveal Search plugin (⌃⇧F) for Markdown; PDF uses View → PDF Full-Text Search…
- Overview mode (O), Zoom plugin (Alt+click)
- PNG per-slide export and PDF export (vertical slides included)

### Integrated presenter console (the only presenter UI)
- The editor window *is* the presenter console: sidebar/list on the left, center preview, right HUD (PDF mode shows PDF bookmark/page thumbnails on the left)
- HUD tool row with five equal large buttons: **Overview / Ink / Laser / Black / White** (icon + label + active state)
- **White screen (W)**: white curtain on the audience window only; presenter preview and HUD stay visible, navigation is frozen, mutually exclusive with blackout
- Page number, timer (pause / reset / target duration with red overtime), editable speaker notes, next-slide thumbnail, prev/next/end controls, page `▾` jump menu
- Clicking the preview advances fragments/slides while presenting
- **Go Back (⌃G)**: toggle between current and previously visited page

### Ink / White Canvas / Laser
- **Ink annotation (P)**: draw directly on the preview while presenting, mirrored live to the audience window
  - Brushes: **Pen** (solid round) and **Highlighter** (translucent, 3× width)
  - 7 colors × 3 widths (thin/medium/thick), per-stroke style memory
  - Contextual brush bar in the HUD: brush picker, Undo (Z), Redo (⇧Z), White Canvas, Clear Page
  - Clear All Annotations from the View menu
  - Annotations are per-slide and **auto-saved** to a sidecar `<deck>.muyan-ink.json` (source file is never modified); restored automatically next time
  - View → Annotation Files: export current slide with ink as PNG, export/import annotation JSON, export annotated PDF (PDF decks)
- **White canvas (⌃⇧K)**: each slide has its own white canvas and ink layer (`sNw`); toggling preserves both slide and white-canvas strokes; mirrored to the audience window; undo/redo/clear operate on the active canvas
- **Laser pointer (L)**: fading trail, mirrored to the audience window; View → Laser Style has Red Laser / White Dot / Red Ring presets plus a **Custom Appearance editor** (dot/ring/target/square, color, 8–80px size, border width/color, shadow, live preview) and JSON export/import of appearance config

### Audience window
- Single display: 16:9 floating window in the top-right corner (never covers the editor)
- Multiple displays: borderless fullscreen on the external screen, hot-plug aware, movable to a chosen display/desktop
- **Directly operable**: left click / tap = next, right click = previous; arrow keys, Space, PageUp/PageDown, Home/End; all input is forwarded to the main presenter so editor, HUD and audience stay in sync

### Phone remote (LAN)
- View menu → "Phone Remote… (LAN)": shows a LAN URL, a **6-digit pairing code** and a QR code (first scan auto-pairs; or open `http://<LAN-IP>:8765` and type the code)
- **Pairing codes expire after 10 minutes**; View → Refresh Phone Remote Pairing Code… issues a new code; 5 wrong attempts in 60s trigger 429; paired tokens can be rotated via `/api/rotate` (old token revoked)
- After pairing the phone keeps a device token in localStorage and reconnects without re-entering; View → "Paired Remote Devices…" lists and removes devices (removal revokes access immediately)
- Unpaired requests / wrong codes get 401/403; APIs only accept paired tokens (`?t=`), the old `?k=` no longer authorizes APIs
- Phone browser page: Previous / Next / Go Back / White Canvas / Timer pause-resume / Black / White / End Presentation; live page number, speaker notes and timer
- **Live push**: `/api/events` (SSE, ~350ms state pushes); actions `/api/next` `/prev` `/back` `/black` `/white` `/whitecanvas` `/timer` `/end` `/start`
- Access code `?k=` required; missing/wrong code returns 403; trusted local network only
- Built with Network.framework NWListener on port 8765, no third-party libraries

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
| PDF | PDFKit (open/render/outline/search/export), CoreGraphics (vector PDF + ink overlay), custom `muyan-pdf://` URL scheme handler, NSCache |
| Markdown | cmark-gfm (`swift-cmark-gfm`) + Yams (YAML frontmatter) |
| Math / diagrams | KaTeX 0.16.11, Mermaid 10.9.1, highlight.js |
| Phone remote | Network.framework (NWListener local HTTP/SSE), CoreImage (QR code) |
| System integration | FSEvents C shim; SkyLight private APIs via dlsym (desktop/display moves, graceful fallback) |
| Distribution | SwiftPM release binary + hand-built `.app` bundle + ad-hoc code signature + DMG (hdiutil UDZO) |
| AI development tools | **Hermes Agent + DeepSeek Flash (deepseek-flash)** |

The app makes **no external network requests at runtime** (except background iframes explicitly added by the deck author). The phone remote is off by default and only listens on the local network port when you enable it.

## Install (DMG)

1. Download `Muyan-0.35.1-arm64.dmg` from [Releases](https://github.com/zlizpro/muyan/releases)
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
bash Scripts/make_dmg.sh         # same + build & verify build/Muyan-0.35.1-arm64.dmg
bash Scripts/regression.sh       # one-shot regression: 22 unit tests + 10 core GUI probes + live remote check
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
| ⌃⇧F | Search slides (Reveal Search; PDF uses View → PDF Full-Text Search…) |
| O | Overview |
| B | Audience blackout / restore (navigation frozen while black) |
| W | Audience white screen / restore (navigation frozen while white) |
| L | Laser pointer (while presenting) |
| P | Ink annotation (while presenting) |
| Z | Undo last stroke (while presenting) |
| ⇧Z | Redo last stroke (while presenting) |
| ⌃⇧K | White canvas / back to slide (per-slide ink layer) |
| ⌃G | Go Back (toggle current / previously visited page) |
| Arrows / Space / PageUp / PageDown | Navigate during presentation |
| Audience window: left / right click | Next / previous |

## Project structure

```
Sources/
├── FSEventsShim/            FSEvents C shim
└── Muyan/
    ├── main.swift / AppDelegate.swift       Entry point + menus
    ├── AppModel.swift                       Document + presentation state + window sync + remote state
    ├── MarkdownPipeline.swift               YAML/frontmatter, --- and -- splitting, cmark-gfm → HTML
    ├── RevealJSBridge.swift                 Reveal template + JS bridge (nav/fragments/ink/laser/whiteboard/curtains/search)
    ├── PreviewWebView.swift                 WKWebView wrapper (message bridge, remote nav, PDF scheme)
    ├── EditorWindowController.swift         Split editor + integrated presenter UI + PDF sidebar/outline
    ├── PresentationHUD.swift                Right HUD (tools/timer/notes/next/page ▾ menu)
    ├── PresenterWindows.swift               Audience window (floating/fullscreen/display & desktop)
    ├── PDFDeck.swift                        PDFKit reading, outline/search, notes, lazy thumbnails
    ├── PDFSchemeHandler.swift               muyan-pdf:// on-demand rendering + NSCache
    ├── PDFInkExporter.swift                 Annotated PDF export (vector page + ink overlay)
    ├── PDFNavigatorController.swift         PDF floating thumbnail panel + full-text search
    ├── RemoteControlServer.swift            LAN HTTP/SSE phone remote
    ├── PointerSettingsWindowController.swift Custom laser/pointer appearance editor
    ├── RevealCatalog.swift                  Reveal cheat-sheet catalog
    ├── RevealHelpWindow.swift               Cheat-sheet window (⌘/)
    ├── MarkdownTextView.swift / MarkdownEditing.swift / MarkdownHighlighter.swift
    ├── DeckTemplates.swift / NewDeckSheet.swift / ThemeSheet.swift
    ├── DesktopSpaces.swift                  Desktop enumeration/move (SkyLight)
    ├── LibrarySearchWindow.swift            Library search window
    ├── SettingsWindow.swift / SettingsStore.swift
    ├── WelcomeWindow.swift / EditorToolbar.swift / EditorStyle.swift
    ├── FileWatcher.swift / DeckHistory.swift / L10n.swift / DebugProbes.swift
Assets/SlideView/            Reveal.js 4.3.1 + themes + plugins + KaTeX + Mermaid (offline)
Scripts/build_app.sh         Release build + .app + sign + install
Scripts/make_dmg.sh          DMG build + verify
Tests/                       MarkdownPipeline / editing / bridge unit tests
docs/                        ARCHITECTURE / CHANGELOG / PROGRESS / ROADMAP / PDF docs
```

## Docs

- Architecture: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- Progress dashboard: [docs/PROGRESS.md](docs/PROGRESS.md)
- Changelog: [docs/CHANGELOG.md](docs/CHANGELOG.md)
- Roadmap: [docs/ROADMAP.md](docs/ROADMAP.md)
- PDF plans & architecture: [docs/PDF_PRESENTATION_PLAN.md](docs/PDF_PRESENTATION_PLAN.md), [docs/PDF_ARCHITECTURE.md](docs/PDF_ARCHITECTURE.md)
- PDF P1/P2/P3 progress: [PDF_P1_PLAN.md](docs/PDF_P1_PLAN.md), [PDF_P2_PLAN.md](docs/PDF_P2_PLAN.md), [PDF_P3_PLAN.md](docs/PDF_P3_PLAN.md)
- PDF future enhancements (P4–P7): [docs/PDF_ENHANCEMENT_PLAN.md](docs/PDF_ENHANCEMENT_PLAN.md)
- Third-party notices: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)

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
- PDF decks currently do not support: forms/embedded video/JS actions (optional future work)
- Encrypted PDFs are not supported; damaged/encrypted PDFs show an error
- Phone remote is LAN HTTP with a 4-digit code (no TLS / trusted-device memory); trusted networks only
- No multi-device multiplex; background iframes require network access
