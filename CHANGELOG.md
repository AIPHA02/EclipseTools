# Changelog

All notable changes. The format follows [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]
### Changed
- The egg timer's "1 min left" button is now called "Missed tick", with a short explanation and a tooltip.

### Added
- Two versions per release: `PokemmoTools.exe` with Media Controls and `PokemmoTools-NoMedia.exe` without them.
- Grid: **Reset** button that sets line width and opacity back to the defaults.
- Grid Overlay: **Fit on screen** lets you drag the grid and the Breed frame into place (move, resize by edges or corners) instead of typing numbers. Enter saves, Esc cancels.
- Grid Overlay: line width (1–6 px) and opacity (20–100 %) per profile. Share codes carry them as `PMTGRID2`; old `PMTGRID1` codes still import.
- Grid Overlay: Fit on screen works on every monitor; a grid that is on no screen is brought back to the main monitor, and Launch warns about it.
- Media Controls: play/pause, next and previous track for Spotify, YouTube in a browser and other players, and their volume (only the playing app, never the game or the Windows volume). Optional global hotkeys that also work inside the game.
- A small media strip in the Egg Timer (also in compact view) and the Honey Tree Timer.

## [1.0.1] - 2026-12-14
### Changed
- The egg timer's "1 min left" button is now called "Missed tick": press it when you missed an egg tick, and the egg hatches on the next tick.

## [1.0.0] - 2026-12-14
### Added
- Grid profiles: save as many grid layouts as you like and share them with a copy-and-paste code.
- Egg timer: "Hatched now" button to set the tick second, hatch counter, taskbar flash and a repeated alert sound.
- Honey timer: optional early warning, taskbar flash and a repeated alert sound.
- Launcher: a short description for each tool, version number, "Playing" state for Subway Surfers.
- Version information in the exe, SHA-256 checksums and a build attestation with every release.
- You can play your own video by putting `subway.mp4` next to the exe.
- `CONTRIBUTING.md`, `SECURITY.md`, `ASSETS.md`, `SIGNING.md` and issue templates.

### Changed
- New look: calmer palette, custom icons, a plain "Pin on top" toggle, one launcher picture.
- Closing the egg or honey window minimizes it and the timer keeps running.
- The grid toggle key defaults to F9 for new installs (saved keys are kept).
- Files the program unpacks now live in `%LocalAppData%\PokeMMO Tools` and are rewritten at every start.
- The build pins its tools to exact versions and verifies their checksums.

### Fixed
- Smoother dragging of the Subway Surfers window, a sharper video and launcher picture.
- Several timing edge cases in the egg timer after sleep or clock corrections.
- Hand-edited or invalid settings can no longer break the grid.

## 1.0.0
First public version: grid overlay, egg timer with atomic clock, honey tree timer.
