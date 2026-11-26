# Changelog

All notable user-facing changes to Mist are documented here.

The release workflow embeds each release's section (matched by the `## <version>`
heading) into the Sparkle appcast, so it appears as formatted release notes in
the in-app update dialog.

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
