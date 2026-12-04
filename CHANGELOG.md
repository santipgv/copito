# Changelog

All notable changes to Copito are listed here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [semantic versioning](https://semver.org).

## [Unreleased]

### Removed
- Snow on top of the Dock: it never lined up well and got stuck. Copito no longer asks for Accessibility permission, which was only used for it. Snowmen and trees that were sitting on the Dock move down to the ground.

### Changed
- The Three Kings now ride by to a cheerful villancico (flute, tambourine, zambomba and camel bells) instead of the old bells loop. Original melody in the style of Spanish carols.

### Fixed
- Full-screen detection now combines the system's list of spaces with a window check, so if one fails on a given macOS version the other still hides the snow. The panel shows "paused: full screen", and `~/Library/Logs/Copito.log` (included in the diagnostics) records what Copito saw.
- The installer waits for the old Copito to quit before opening the new one (fixes error -600 after installing).
- The snowball pile no longer floats in front of app windows on other desktops: it now sits at desktop level, like the presents.
- With several displays: snow now settles at the bottom of every display (a thin layer on the secondary ones, where the plow doesn't go); snowmen and trees on another display rest on its own ground and the elves come to that display; you can double-click to plant trees there too.
- Copito, the presents, the greeting and the nightly mischief stay on the main display (the one with the menu bar) instead of jumping to whichever display has the active window.
- Ground snow, Dock snow, snowballs, presents, snowmen, trees and Copito no longer show on top of apps in full screen. Copito hides them as soon as you swipe to a full-screen space and brings them back when you return to the desktop; with several displays, only the full-screen one is cleared.

## [1.0.0] - 2026-12-03

First versioned release.

### Added
- Falling snow in three depths with wind gusts; snow that settles on windows, desktop widgets, the ground and the Dock.
- Snowplow that pushes the real ground snow into a berm and leaves snowballs; snowmen built by stacking balls; Christmas trees with decorations.
- Elves that melt snowmen or chop trees on right-click; Santa, the Three Kings, shooting stars.
- Frost in the corners, icicles under windows that play Jingle Bells on a glockenspiel when they snap.
- Advent calendar with present boxes on the desktop (readings and true Christmas stories, in Spanish and English).
- Copito's Nightly Mischief: snowmen, forest, snowstorm, message and the new "Wild Night", stronger as Christmas gets closer, always undoable, placed outside the Dock. "Replay mischief" in the panel.
- Visual settings panel reusable for other seasons; bilingual app (Spanish and English) with a language setting.
- Pauses for calls, presentations, battery saving and a covered desktop; season from December 1 to January 6 with a thaw.
- Versioning: `VERSION` file, build number and commit in the app, version in the panel header, menu and "About Copito", a bubble after updating, `release.sh` and this changelog.
- GitHub "Release" workflow: publishing a release builds the app on a Mac runner and attaches `Copito-X.Y.Z.zip`.
- Install instructions for end users (download the release zip, "Open Anyway"); building from source is now a developer section.

### Changed
- Copito no longer sets its wallpaper on first launch; wallpapers are only applied when you choose one.
- Copito's wallpapers are applied from a copy in Application Support, so deleting or reinstalling the app no longer leaves a grey desktop. Existing installs are moved over automatically, unless you already picked another wallpaper.
- Your original wallpaper comes back at the end of the season.

### Security
- `Diagnose Copito.command` hides your custom message, wallpaper paths and home folder, so the diagnostics file is safe to share.

[Unreleased]: https://github.com/santipgv/copito/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/santipgv/copito/releases/tag/v1.0.0
