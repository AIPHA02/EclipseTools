# PokeMMO Tools

Small Windows helpers for [PokeMMO](https://pokemmo.com): a grid to click the right Pokémon in the PC box, an egg timer that follows the server tick, and a honey tree timer, plus music controls you can use without leaving the game. Free, open source, one exe, nothing to install.

## Screenshots

<p align="center"><img src="docs/images/launcher.png" alt="The launcher" width="320"></p>

**Grid Overlay**: a click-through grid over the PC box, with a frame for the Breed button.

<img src="docs/images/grid-overlay.png" alt="The grid drawn over the PC Deposit Box in PokeMMO" width="760">

The pink frame marks the Breed button, so you can breed without hunting for it.

<img src="docs/images/breeding.png" alt="The breed frame on the Breed button in the Breeding window" width="620">

**Egg Timer**: full view with all settings, and the compact view to keep next to the game.

<img src="docs/images/egg-timer.png" alt="The egg timer in its full and compact views" width="560">

| Tool | What it does |
| --- | --- |
| **Grid Overlay** | Draws a click-through 10×6 grid over the PC box, plus a frame for the Breed button, so you always click the right Pokémon. Save several layouts as **profiles** and share them with a copy-and-paste code. |
| **Egg Timer** | Plays a sound a few seconds before an egg hatches, so you can stop breeding and refill your incubators. The time comes from an atomic clock (NTP), not from your PC clock. |
| **Honey Tree Timer** | One 1-hour timer for your honey route, with a sound (and an optional early warning) when the trees have respawned. |
| **Media Controls** | Play, pause and skip songs in Spotify, YouTube or any other player, and change their volume, without leaving the game. Set your own hotkeys if you like. |

Every tool opens in its own window. Each window can be minimized and has a **Pin on top** toggle. The timers flash their taskbar button and repeat their sound when it is time. A small extra, **Subway Surfers**, plays a muted gameplay loop in the corner of the screen.

> Not affiliated with PokeMMO, Nintendo or The Pokémon Company. The tools never read or change the game: the grid is a separate transparent window drawn on top of your screen, and the timers only count time. As always, check the rules yourself if you are unsure.

## Quick start

1. Download `PokemmoTools.exe` from the [latest release](../../releases/latest) and run it from its own folder. Don't need music controls? Take `PokemmoTools-NoMedia.exe` instead.
2. **Egg Timer:** press **Hatched now** the moment an egg hatches (this sets your server's tick second), then **Restart cycle** when your eggs start.
3. **Grid Overlay:** press **Fit on screen** and drag the grid onto the PC box once, then toggle it with `F9`.

## Download

Every release has two versions. Pick one:

| File | What's in it |
| --- | --- |
| `PokemmoTools.exe` | Everything, including **Media Controls**. |
| `PokemmoTools-NoMedia.exe` | The same without Media Controls: no media buttons in the timers and no media hotkeys. |

Both use the same `Settings.ini`, so you can switch at any time. Get one from the [latest release](../../releases/latest). Windows 10 or 11 (64-bit) is enough. Put the exe in its own folder; it creates `Settings.ini` next to itself (or in `%AppData%\PokeMMO Tools` if that folder is read-only). The version is shown at the bottom left of the launcher.

The exe is not signed with a code-signing certificate yet, so Windows SmartScreen or your antivirus may warn about it. This is common for compiled AutoHotkey programs. You can check what you downloaded:

- Every release has a `SHA256SUMS.txt` with both files. Compare it with `certutil -hashfile PokemmoTools.exe SHA256` (or the NoMedia file).
- GitHub attests that the exe was built from this repository: `gh attestation verify PokemmoTools.exe --repo AIPHA02/ScraggyTools`.

See [SIGNING.md](SIGNING.md) and [SECURITY.md](SECURITY.md) for details. To avoid the exe altogether, [run it from source](#run-from-source).

Every push to `main` also updates a **Test build** pre-release with the newest code. It is meant for testing, not for everyday use.

### Run from source
1. Install [AutoHotkey v2](https://www.autohotkey.com).
2. Download this repository and double-click `PokemmoTools.ahk`.

## How to use

### Grid Overlay
1. Press **Fit on screen** and drag the grid onto the PC box: drag inside a box to move it, drag its edges or corners to resize it. Do the same with the Breed frame. `Enter` or **Done** saves, `Esc` or **Cancel** puts everything back. While you drag, clicks don't reach the game; afterwards the grid is click-through again.
   Or press **Pick area** next to *Grid*, hover the top-left corner of the box and press `Space`, then the bottom-right corner and press `Space` again (`Esc` cancels). Do the same for *Breed box*.
2. Press **Launch**. **Save** keeps your numbers.
3. The toggle key (default `F9`) shows and hides the grid. It is not passed to the game; start a key with `~` if the game should still receive it.
4. It needs PokeMMO in windowed or borderless mode. Exclusive fullscreen hides the overlay.
5. Any monitor works, also one left of or above the main screen (negative X / Y). **Fit on screen** covers every screen; a profile from another monitor layout that is on no screen starts on the main monitor. If your monitors use different display scaling (for example 100 % and 150 %), the grid can be slightly off on one of them; the same scaling on every monitor avoids that.

**Profiles:** the *Profile* list holds one layout per screen resolution or UI scale. Use **New**, **Duplicate**, **Rename** and **Delete** to manage them. Two profiles (2560×1440 and 1920×1080) are included, and your settings from older versions are converted automatically.

**Line width and opacity:** each profile has its own *Line width* (1–6 px, default 3; the Breed frame is 1 px thicker) and *Opacity* (20–100 %, default 100). They apply on **Launch** or **Save**. **Reset** sets both back to the defaults and saves.

**Sharing:** **Copy share code** puts a one-line code on the clipboard. Paste it into a forum post or message. Someone else presses **Paste share code**, checks the name and adds your layout as a new profile. The code only contains the name and the numbers (format described at the top of `src/GridOverlay.ahk`). A profile with its own line width or opacity is copied as a `PMTGRID2:` code that carries both; one with the defaults is copied as a `PMTGRID1:` code, which older versions can read too. Old `PMTGRID1:` codes still work and get the defaults.

### Egg Timer
- **Tick second:** eggs hatch on a server tick, always at the same second of the minute, and it only changes when the server restarts. Type that second (0–59), or press **Hatched now** the moment an egg hatches. Until it is set, the timer says so and does not start.
- **Method:** Flame Body = 5 ticks, Flame Body + donator = 4 ticks.
- **Restart cycle** when your eggs start. The egg hatches on the Nth upcoming tick, then the next cycle starts by itself.
- **Missed tick:** for when you missed an egg tick. The timer jumps to the next server tick, so the egg hatches on that tick instead of a full cycle later.
- **Heads-up:** how many seconds before the hatch the heads-up sound plays. A very quiet tick plays on every server tick, and a different sound at the hatch. Heads-up and hatch sounds repeat and flash the taskbar button.
- **Hotkeys:** both buttons have a global hotkey (default `F2` and `F3`) that works while the game has focus. Change them in the window; a field applies when you click elsewhere. They are not passed to the game unless the key starts with `~`. Examples: `F2`, `^r` (Ctrl+R), `~XButton1`. Leave a field empty for no hotkey.
- **Closing or minimizing** the window keeps the timer and its hotkeys running. **Stop** ends the cycle.
- **Compact** shrinks the window to the countdown, so it can stay on top of the game. **Hatched this session** counts the hatches since you started the program.

### Honey Tree Timer
Press **Start** when you use honey on the first tree of your route. The timer runs for exactly one hour and survives closing the program. **Warn** sets an early warning, 0–30 minutes before the respawn (0 turns it off). **Clear** stops the timer. Closing the window keeps the timer running.

### Media Controls
**▲ Compact** (top left) shrinks the window to the play buttons; the Honey Tree Timer has the same switch and shrinks to its countdown, like the Egg Timer. A small row of the same buttons (previous, play/pause, next, volume down, volume up) also sits in the Egg Timer, even in its compact view, and in the Honey Tree Timer. Controls whatever Windows is playing: Spotify, YouTube in your browser and other players. **Previous**, **Play / pause** and **Next** work like the media keys on a keyboard, so the player doesn't need to be in front. The volume buttons and slider change only the app that is playing, like the Windows volume mixer: Spotify gets louder or quieter, the game and the Windows volume stay as they are. **Mute** mutes only that app. While Spotify plays, the window shows the song. Under **Hotkeys** you can set your own keys for every button, for example `^!Space` for Ctrl+Alt+Space. They work everywhere, also inside the game, as long as the program runs. Like the other hotkeys, they are not passed to the game unless the key starts with `~`. Leave a field empty for no hotkey. Media Controls are only in `PokemmoTools.exe`.

### Sounds
Every sound can be replaced with your own `.wav` or `.mp3` (**Pick**), tested (**Test**) or reset to the built-in one. The volume slider only changes these sounds, never the Windows volume.

Every window reopens where you left it. To play your own video in the Subway Surfers window, put a file named `subway.mp4` next to the exe.

## Settings

Everything is stored in `Settings.ini`: `[General]` (grid toggle key, tick second, heads-up seconds, method, egg hotkeys, compact view), `[Grid]` (active profile) and one `[GridProfile n]` section per profile (name, grid and Breed box position, size and color, `LineWidth` 1–6, `Opacity` 20–100), `[Audio]` (volume, chosen sound files, tick sound on/off), `[Honey]` (the running timer, `WarnMinutes` 0–30, compact view), `[Media]` (compact view, media hotkeys: `PlayPauseHotkey`, `NextHotkey`, `PrevHotkey`, `VolUpHotkey`, `VolDownHotkey`, `MuteHotkey`), `[Clock]` (`Enabled=0` turns all network access off) and `[Windows]` (window positions).

## The atomic clock

The timers never trust the PC clock. At start-up, and every 10 minutes, the program asks internet time servers (`time.cloudflare.com`, `time.google.com`, `pool.ntp.org`) over NTP, measures how far the PC clock is off, and applies that offset. If NTP is blocked it falls back to an HTTPS time check (less precise). The status line in each timer shows the result, for example `synced ±20 ms`. Nothing else is sent anywhere. (If the Subway clip has to fall back to Edge or Chrome, that browser may make its own connections.)

## Contributing

Issues and pull requests are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) explains the project layout, how to build it and what to check before opening a pull request.

## Assets and licence

The code is under the MIT licence, see [LICENSE](LICENSE). Not every file in `assets/` is covered by it (the launcher drawing, the icon and the Subway Surfers clip are not), see [ASSETS.md](ASSETS.md). Changes are listed in [CHANGELOG.md](CHANGELOG.md).
