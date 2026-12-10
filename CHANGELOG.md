# Changelog

All notable user-facing changes to Mist are documented here.

The release workflow embeds each release's section (matched by the `## <version>`
heading) into the Sparkle appcast, so it appears as formatted release notes in
the in-app update dialog.

## 1.1.2 - 2026-12-10

### Changed

- Settings window now uses a native macOS split view sidebar and unified toolbar, fixing traffic light button placement and aligning titles, subtitles, and actions cleanly across macOS 14 through macOS 26+.
- Unified monochrome SF Symbol icons across the sidebar navigation (`History`, `General`, `AI Agents`, `About`), menu bar popover header, and quick context menu.
- Simplified the Host editor toolbar to keep only **Test** and **Save** (default host selection, duplicate, and delete stay in the sidebar list and its right-click menu).
- Host configuration now shows a live example preview under Save Path, keeps status banners pinned while scrolling, and adds `⌘N` / `⌘S` shortcuts via the File menu.
- Settings cards cap cleanly at a centered maximum width on wide windows, and popover host switcher, sidebar rows, and history rows now share consistent hover states.

### Fixed

- Right-clicking a host in the sidebar or an entry in History no longer draws a sharp full-width rectangular border around the rounded row.
- Fixed Light/Dark appearance updates on hoverable buttons and sidebar items, text overlap in General's Finder Extension row and History metadata column, and secret field focus/scrolling when toggling visibility.

## 1.1.1 - 2026-12-09

### Added

- Settings → AI Agents: a setup prompt you can copy into Claude Code, Codex, Cursor or any MCP-capable agent so it connects to Mist by itself, one-click commands and JSON for each client, and whether the `mist` command is installed.

### Changed

- About shows the version alone. The build number shown after it was an internal value derived from the version (10100 for 1.1.0).
- Updated Sparkle, the update framework, to 2.10.1.

## 1.1.0 - 2026-12-09

### Added

- `mist` command: upload files, standard input or the clipboard from the terminal and get the URLs printed (`mist upload`), with a choice of host, output format and JSON output. `mist hosts` and `mist history` list hosts and recent uploads. Homebrew installs the command; see docs/cli.md to link it manually.
- MCP server (`mist mcp`) so AI agents such as Claude Code can upload files and content through your Mist hosts.
- Uploads made from the command line or by agents appear in the History window right away, even while Mist is running.

### Changed

- New app icon: three overlapping glass bubbles, built for the macOS 26 Liquid Glass look and its light, dark, clear and tinted icon styles.
- Redesigned menu bar: clicking the icon opens a popover where you can drop files, upload from the clipboard or disk, switch host and link format, and copy a recent upload with one click. The popover's power button quits Mist.
- Redesigned Settings: one window with a sidebar listing your hosts, plus History, General and About. Add, import and export hosts from the sidebar.
- "Check for Updates…" is now in Settings → General → Updates.

### Fixed

- Compressing iPhone HDR photos (HEIC or JPEG with an HDR gain map) no longer leaves them washed out, with colors that look covered by a gray film. Mist now re-encodes the photo as it is stored and keeps its gain map and color profile.
- Compression no longer drops all but the first frame of animated GIFs; they upload unchanged.
- "Remove EXIF metadata" alone no longer re-encodes JPEGs: metadata is removed without touching the pixels, and the photo keeps its orientation.

## 1.0.16 - 2026-11-25

### Fixed

- JPEG uploads no longer fail silently when "Remove EXIF metadata from images" is on. The EXIF data is now stripped correctly and the upload proceeds ([#3](https://github.com/missuo/mist/issues/3)).

## 1.0.15 - 2026-07-16

### Added

- Automatic updates via Sparkle: Mist now checks for new versions every 6 hours, and you can check manually with "Check for Updates..." in the menu bar.
- Releases are signed with a Developer ID certificate and notarized by Apple, so downloads open without Gatekeeper warnings.
- Finder extension: "Upload via Mist" now appears directly in Finder's right-click menu (enable MistFinder in System Settings → Extensions). This replaces the Automator-based Services integration, which lived one level deep in the Services submenu.
- Mist offers to open System Settings when the Finder extension is disabled: once on first launch, and any time via "Enable Finder Extension..." in the menu bar menu (shown only while it is off).
- Provider icons now show inside the provider dropdown and the menu bar Host submenu.

### Fixed

- Image compression is now truly off by default. Older builds stored a legacy compression value of 100, which silently re-encoded uploaded images (roughly 75% JPEG quality); that value is now treated as "off", so images upload untouched unless you explicitly pick a quality of 10-90 in Preferences.
