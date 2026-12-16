# Contributing

Thanks for helping. PokeMMO Tools is a small AutoHotkey v2 program that builds into one exe, `PokemmoTools.exe`, so most changes are quick to try.

## Run it from source
1. Install [AutoHotkey v2](https://www.autohotkey.com/) (64-bit).
2. Clone the repo and double-click `PokemmoTools.ahk`.

Your `Settings.ini` is ignored by git.

## Project layout
| Path | What it is |
|---|---|
| `PokemmoTools.ahk` | Entry point. It only `#Include`s the files in `src/` and holds the exe metadata. |
| `src/Common.ahk` | Shared look (palette, fonts), window helpers, hotkeys, sounds, settings helpers. |
| `src/Clock.ahk` | Atomic clock (NTP over UDP, HTTPS fallback). |
| `src/GridOverlay.ahk`, `EggTimer.ahk`, `HoneyTimer.ahk`, `Subway.ahk` | One file per tool. |
| `src/Media.ahk` | The music buttons in the timers and the `[Media]` hotkeys. |
| `src/Launcher.ahk`, `Startup.ahk` | The main window and the start-up sequence. |
| `src/Version.ahk` | `APP_VERSION`. The build replaces it with the release version. |
| `src/embedded/` | **Generated.** Pictures and sounds as base64 so the exe is one file. |
| `assets/` | The source files for `src/embedded/`. |
| `tools/` | `embed_assets.py` (assets to `src/embedded/`), `make_background.py` and `make_icon.py` (draw the launcher picture and the icon), `bundle.py` (one flat script per version, in `dist/`), `check_static.py` (static checks), `check_embedded.py` (`src/embedded/` matches `assets/`; both checks also run in the build), `make_background.py` (the rows of the launcher picture). |

After changing anything in `assets/`, run `python tools/embed_assets.py`, check with `python tools/check_embedded.py` and commit the result.

## Conventions
- AutoHotkey **v2** only. Four-space indent, `:=` for assignment, one function per job, a comment that says *why* where it is not obvious.
- Functions are assume-local: declare `global` before the first use of a global in a function.
- Shared colours come from the `UI_*` / `ACCENT` / `COL_*` constants in `Common.ahk`. Do not hard-code colours or add emoji to the UI.
- Check that nothing clips at 100%, 125% and 150% display scaling.
- Settings are validated when read and when saved. A bad value must fall back to a default, never raise an error.
- Keep the licence note in `ASSETS.md` correct when you add or replace an asset.

## Testing
There are no automated tests yet (the timing maths is the best candidate if you want to add some). Before opening a pull request, run the program and go through this list:
- Launcher opens, every row opens its window, closing a window does not exit the program.
- Grid Overlay: **Fit on screen** and **Pick area** work, the toggle key shows and hides the grid, profiles can be added and shared.
- Egg Timer: set the tick second (**Hatched now**), press **Start hatching**, the heads-up and hatch sounds play, the next cycle starts by itself, **Missed tick** jumps to the next tick, the clock status says "synced".
- Honey Tree Timer: **Start**, **Restart**, **Clear**, the **Warn** early warning.
- **▲ Compact** in both timers: the window shrinks to the countdown and the music buttons, and grows back.
- Music buttons in both timers: play / pause, skip, app volume (the game's volume stays as it is).
- Close and reopen: windows come back where you left them.

## Pull requests
Small, focused pull requests are easiest to review. Describe what changed and how you tried it. Screenshots help for anything visual. The build runs on every push and attaches the exe to the run, so reviewers can try your change without installing AutoHotkey. Every push to `main` also updates the **Test build** pre-release (`nightly`) with the newest code; it is meant for testing, not for everyday use.

## Working with AI agents

The repo is set up for Claude Code with the pstack workflow skills (`.claude/settings.json`). Agents follow `AGENTS.md`; see its "pstack" section for how the two fit together.
