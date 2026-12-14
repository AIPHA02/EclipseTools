# PokeMMO Tools

Small Windows tools for [PokeMMO](https://pokemmo.com), written in [AutoHotkey v2](https://www.autohotkey.com).

| Tool | What it does |
| --- | --- |
| **Grid Overlay** | Draws a click-through 10×6 grid over the PC box, plus a highlight frame (for example around the Breed button), so clicking the right Pokémon is easier. |
| **Egg Timer** | Plays a sound a few seconds before your egg hatches, so you can stop breeding and refill the incubators. Time comes from an atomic clock (NTP), not from the PC clock. |
| **Honey Tree Timer** | One 1-hour timer for your honey route, with a sound when the trees have respawned. |

Every tool opens in its own window. Each window can be minimized and has a **PiP** toggle (always on top). A small extra, **Subway Surfers**, plays a muted gameplay loop in the corner of the screen.

> Not affiliated with PokeMMO, Nintendo or The Pokémon Company. The tools never read or change the game: the grid is a separate transparent window drawn on top of your screen, and the timers only count time.

## Download

Get `PokemmoTools.exe` from the [latest release](../../releases/latest) and run it. Nothing else to install: Windows 10 or 11 is enough. Put it in its own folder; it creates `Settings.ini` next to itself.

Windows SmartScreen or your antivirus may warn about the exe, because it is new and unsigned (this happens with most compiled AutoHotkey scripts). Choose *More info → Run anyway*, or run the source (below) if you prefer.

### Run from source
1. Install [AutoHotkey v2](https://www.autohotkey.com).
2. Download this repository and double-click `PokemmoTools.ahk`.

To compile it yourself, right-click `PokemmoTools.ahk` and choose **Compile script** (Ahk2Exe, base file *v2 64-bit*).

## How to use

### Grid Overlay
1. Press **Pick area** next to *Grid*, hover the top-left corner of the box and press `Space`, then the bottom-right corner and press `Space` again (`Esc` cancels). Do the same for *Breed box*.
2. Press **Launch** for your resolution, then **Save** to keep the numbers.
3. The toggle key (default `Up`) shows and hides the grid. It is only grabbed while a grid exists.

Two resolution profiles are included (2560×1440 and 1920×1080); change the numbers to fit your setup.

### Egg Timer
- **Tick second**: eggs hatch on a server tick, always at the same second of the minute. Enter that second (0–59). It only changes when the server restarts.
- **Method**: Flame Body = 5 ticks, Flame Body + donator = 4 ticks.
- **Reset** when your eggs start. The egg hatches on the Nth upcoming tick.
- **1 min left**: you missed the hatch; it now hatches on the next tick.
- **Hotkeys**: both buttons have a global hotkey (default `F2` and `F3`) that works while the game has focus. Change them in the window; the field applies when you click elsewhere. They are only active while the Egg Timer window is open (minimize it, don't close it), and the game won't receive those keys. Examples: `F2`, `^r` (Ctrl+R), `XButton1`. Leave a field empty for no hotkey.
- **Heads-up**: how many seconds before the hatch the heads-up sound plays.
- A quiet tick plays on every server tick, a different sound at the hatch, and then the next cycle starts by itself.
- **Compact** shrinks the window to the countdown, so it can stay on top of the game.

### Honey Tree Timer
Press **Start** when you use honey on the first tree of your route. The timer runs for exactly one hour and survives closing the window or the program.

### Sounds
Every sound can be replaced with your own `.wav` or `.mp3` (**Pick**), tested (**Test**) or reset to the built-in one. The volume slider only changes these sounds, never the Windows volume.

Every window reopens where you left it.

## Settings

Everything is stored in `Settings.ini` next to the program: `[General]` (grid toggle key, tick second, heads-up seconds, method, egg hotkeys), one section per resolution (`[1440]`, `[1080]`), `[Audio]` (volume, chosen sound files), `[Honey]` (the running timer) and `[Windows]` (window positions).

## The atomic clock

The timers never trust the PC clock. At start-up, and every 10 minutes, the program asks internet time servers (`time.cloudflare.com`, `time.google.com`, `pool.ntp.org`) over NTP, measures how far the PC clock is off, and applies that offset. If NTP is blocked it falls back to an HTTPS time check. The status line in each timer shows the result (for example `synced ±20 ms`).

## Project layout

```
PokemmoTools.ahk     entry point: #Includes everything in src/
src/                 the program (one file per tool, plus shared code)
  embedded/          generated: assets as base64 (see below)
assets/              the launcher picture, icon, sounds and video
tools/               build helpers (Python 3)
.github/workflows/   builds the exe for releases
```

- `python tools/embed_assets.py` regenerates `src/embedded/` after you change a file in `assets/`. AutoHotkey can't carry binary files, so they live in the script as base64 text.
- `python tools/bundle.py` writes the whole program as one file, `dist/PokemmoTools.ahk`.

### Releasing
The workflow in `.github/workflows/release.yml` compiles `PokemmoTools.exe` on GitHub and attaches it to a release. To publish a version, push a tag:

```
git tag v1.0.0
git push origin v1.0.0
```

(Or create a release with a new tag on GitHub.) *Actions → Build exe → Run workflow* makes a test build without a release; the exe is attached to that run.

### Contributing
Issues and pull requests are welcome. Keep one tool per file, share UI code through `src/Common.ahk`, and keep every window in the same dark look. There is no test suite: please run the tool you changed on Windows before opening a pull request.

## Assets

- `assets/sounds/*.wav` were generated for this project and are covered by the MIT licence.
- `assets/drawing.png` and `assets/background.jpg` (the launcher picture) are a pencil drawing by the author, not covered by the MIT licence. `tools/make_background.py` builds the background from the drawing. Delete both files and the launcher just gets a plain dark background.
- `assets/subway.mp4` is a Subway Surfers gameplay clip. It is **not** covered by the MIT licence, and the game's artwork belongs to its publishers. To use your own clip, replace `assets/subway.mp4` (a muted vertical clip; keep it small, a few MB) and run `python tools/embed_assets.py`. Without a clip the Subway button just says so.

## Licence

MIT, see [LICENSE](LICENSE).
