# EclipseTools

[![Latest release](https://img.shields.io/github/v/release/AIPHA02/EclipseTools?label=release)](../../releases/latest)
[![Licence: MIT](https://img.shields.io/github/license/AIPHA02/EclipseTools)](LICENSE)

**Breeding and honey helpers for [PokeMMO](https://pokemmo.com).** A grid for the PC box, an egg timer on the server tick, a honey tree timer and music buttons, all in one small Windows exe. Free, open source, nothing to install, and it never touches the game.

<p align="center"><img src="docs/images/launcher.png" alt="The EclipseTools launcher with its three tools" width="342"></p>

## What it does

| Tool | In one line |
| --- | --- |
| **Grid Overlay** | A click-through 10×6 grid over the PC box, plus a frame on the Breed button. |
| **Egg Timer** | A sound a few seconds before your eggs hatch, synced to the server tick with an atomic clock. |
| **Honey Tree Timer** | A one-hour timer for your honey route, with an optional early warning. |

Both timers also have **music buttons** (play / pause, skip, app volume) for Spotify, YouTube or any other player, so you don't have to leave the game.

## Quick start

Download `EclipseTools.exe` from the [latest release](../../releases/latest), put it in its own folder and run it. (Up to 3.1.x the program was called ScraggyTools (`ScraggyTools.exe`), up to 3.0.2 PokeMMO Tools (`PokemmoTools.exe`). To update, close the old program first (right-click its tray icon, **Exit**), put the new exe in the same folder, so it finds your settings, and delete the old one.) Then:

1. **Egg Timer:** press **Hatched now** the moment an egg hatches. This sets your server's tick second.
2. **Egg Timer:** press **Start hatching** once, after the first 8 eggs are in your incubator. After that, each cycle starts by itself.
3. **Grid Overlay:** press **Fit on screen** and drag the grid onto the PC box (or use **Pick area**, then **Launch**). `F9` shows and hides it.

## Grid Overlay

<img src="docs/images/grid-overlay.png" alt="The grid drawn over the PC Deposit Box in PokeMMO" width="760">

<img src="docs/images/breeding.png" alt="The pink frame on the Breed button in the Breeding window" width="620">

<img src="docs/images/grid-settings.png" alt="The Grid Overlay settings window" width="420">

- **Fit on screen:** drag the grid and the Breed frame into place. Drag inside a box to move it, drag an edge or corner to resize it. `Enter` or **Done** saves and shows the grid; `Esc` or **Cancel** puts everything back. While you drag, clicks don't reach the game.
- **Pick area** (next to *Grid* or *Breed box*): hover the top-left corner and press `Space`, then the bottom-right corner and press `Space` again. `Esc` cancels. Then press **Save** or **Launch**.
- **Launch** saves the numbers and shows the grid. **Save** only saves.
- **Toggle key** (default `F9`) shows and hides the grid. Click the box and press the new key (it stops listening after 10 s; `Esc` keeps the old key), then **Save**. Any key can be used. The key is global and also reaches the program you are in (the game, a chat box), so a plain letter still types; there is no need to write `~`.
- **Profiles:** one layout per resolution or UI scale. **New**, **Duplicate**, **Rename**, **Delete**. Two are built in: 2560×1440 @ 1.75 and 1920×1080 @ 1.5 UI scaling.
- **Share codes:** **Copy share code** puts your layout on the clipboard as one line of text. Someone else presses **Paste share code** to add it as a new profile. The code only holds the name and the numbers.
- **Style:** *Line width* 1–6 px (default 3; the Breed frame is 1 px thicker) and *Opacity* 20–100 % (default 100), per profile. **Reset** puts both back.
- Needs PokeMMO in **windowed or borderless** mode. Exclusive fullscreen hides the grid.
- Any monitor works. If your monitors use different display scaling, the grid can be slightly off on one of them.

## Egg Timer

<p align="center"><img src="docs/images/egg-timer-full.png" alt="The Egg Timer, full view" width="300"> <img src="docs/images/egg-timer-compact.png" alt="The Egg Timer, compact view" width="260"></p>

- **Tick second:** eggs hatch on a server tick, always at the same second of the minute (it only changes when the server restarts). Type it (0–59), or press **Hatched now** the moment an egg hatches; a tip shows the second it set, e.g. "Tick second set to :07". Without internet it uses your PC clock and says so. The timer doesn't start until it is set.
- **Start hatching:** press it once, after the first 8 eggs are in your incubator. The eggs hatch on the 4th or 5th tick from now, and from then on each new cycle starts by itself at the hatch. Press it again only to start over, for example after a break.
- **Missed tick:** you missed a tick? The timer jumps to the next server tick, so the egg hatches there instead of a full cycle later.
- **Stop** ends the cycle. Closing the window (X) hides it and the timer and its hotkeys keep running; open the window again from the launcher. Minimize keeps it in the taskbar.
- **Method:** *Flame Body* = 5 ticks, *Flame Body + donator* = 4 ticks.
- **Heads-up (seconds):** how early the warning sound plays (1–120, default 10). A different sound plays at the hatch. Both flash the window's title bar and taskbar button for 3 seconds.
- **Tick:** a softer sound (60 % volume) on every server tick. Untick it to turn it off.
- **Hotkeys:** **Start hatching** `F2` and **Missed tick** `F3` work while the game has focus, from the moment the program starts, also while the Egg Timer window is hidden. Change them in the window (a field applies when you click elsewhere, and a tip confirms it), or leave a field empty for none. Any key can be used (examples: `F2`, `^r` for Ctrl+R, `XButton1`). The keys are global and also reach the program you are in, including the game, so a plain letter still types; there is no need to write `~`.
- **Hatched** counts the eggs you hatched (8 per hatch). The count is kept when you close the program (`[Egg] HatchedEggs` in `Settings.ini`). The compact view shows it at the top, e.g. "580 eggs hatched". **Goal (eggs)** is your own target (0–9999, default 600, 0 = off). The compact view then shows e.g. "580 / 600 eggs", and you get a warning before the goal, one hatch at a time: **Warnings** (0–5, default 2, next to the goal) sets how many; each warning is one hatch (8 eggs) apart. With 2, you hear a warning sound two hatches (16 eggs) before the goal and again one hatch before it, and "2 egg hatches left" or "1 egg hatch left" shows in the compact view for 8 seconds, so you can get your boxes ready. Warnings that would fall at 0 eggs or below are skipped. **Reset** sets the count to 0 and arms the warnings again; from 16 eggs on it asks "Sure?" and resets on the second click within 3 seconds.
- **▲ Compact** (top left) shrinks the window to the countdown and the music buttons. **Pin on top** (top right) keeps it above the game.

## Honey Tree Timer

<p align="center"><img src="docs/images/honey-timer-full.png" alt="The Honey Tree Timer, full view" width="260"></p>

- Press **Start** when you put honey on the first tree of your route. The timer runs for exactly one hour, then plays a sound and flashes the title bar and taskbar button for 3 seconds.
- **Restart** (while running) starts the hour again; **Clear** stops it.
- **Start key** (optional, empty by default): a hotkey that does the same as **Start** / **Restart**, everywhere, also in the game and while the window is closed. Type it in AutoHotkey style, e.g. `F8` or `^!h` for Ctrl+Alt+H; the same advice applies as for the Egg hotkeys. It is applied when you leave the field.
- **Warn:** an early warning 0–30 minutes before the respawn (0 = off).
- The timer survives closing the window and even the program.
- **▲ Compact** and **Pin on top** work like in the Egg Timer.

## Music buttons

Both timers have a row of music buttons, also in compact view: **previous**, **play / pause**, **next**, **Vol −** and **Vol +**. Rest the mouse on a button to see what it does.

- They control whatever Windows is playing (Spotify, YouTube in a browser, other players), like the media keys on a keyboard. The player doesn't need to be in front.
- **Vol −** / **Vol +** change only the app that is playing, in 5 % steps, like the Windows volume mixer. The game and the Windows volume stay as they are.
- **Hotkeys** (optional) go in `Settings.ini`, section `[Media]`: `PlayPauseHotkey`, `NextHotkey`, `PrevHotkey`, `VolUpHotkey`, `VolDownHotkey`, `MuteHotkey`. Example: `PlayPauseHotkey=^!Space` for Ctrl+Alt+Space. They work everywhere, also in the game, and are not passed to the game unless the key starts with `~`. After changing one, right-click the tray icon and choose **Reload settings**: no restart needed. A key that can't be used (invalid or already taken) is named in a tooltip and stays off.

## Sounds and windows

- Every sound can be replaced with your own `.wav` or `.mp3` (**Pick**), played (**Test**) or set back to the built-in one (**Reset**).
- The **Volume** slider sets only this program's volume. Other apps and the Windows volume stay as they are.
- Every window reopens where you left it and can be minimized.
- **Launcher:** `Tab` or the arrow keys pick a row, `Enter` or `Space` opens it. Its X hides it to the tray; the program keeps running.
- **Tray icon:** a click opens the launcher. Hover it to see running timers, e.g. "Egg 3:12 · Honey 41:05". Right-click for the tools, **Show grid**, **Start / Clear honey timer**, **Start with Windows**, **Reload settings** and **Exit** (asks first while a timer runs). The launcher's X only hides it to the tray; starting the program a second time shows the launcher of the copy that is already running (it never closes it).

## Settings

Everything is saved in `Settings.ini` next to the exe (or in `%AppData%\EclipseTools` if that folder is read-only). You rarely need to edit it by hand.

| Section | Keys |
| --- | --- |
| `[General]` | `ToggleKey` (grid), `HatchSecond` 0–59, `AlertSeconds` 1–120, `CycleMode` (1 = Flame Body, 2 = + donator), `ResetHotkey`, `OneMinuteHotkey`, `GoalEggs` 0–9999, `GoalWarnings` 0–5, `Compact` |
| `[Egg]` | `HatchedEggs` (the saved egg count) |
| `[Grid]` | `ActiveProfile` |
| `[GridProfile n]` | `Name`, `GridX/Y/W/H`, `GridColor`, `BreedX/Y/W/H`, `BreedColor`, `LineWidth` 1–6, `Opacity` 20–100 |
| `[Audio]` | `Volume` 0–100, `HeadsUpSound`, `TickSound`, `HatchSound`, `HoneySound`, `TickSoundOn` |
| `[Honey]` | `End` (the running timer), `WarnMinutes` 0–30, `StartKey` (hotkey, empty = none), `Compact` |
| `[Media]` | The six media hotkeys (see [Music buttons](#music-buttons)) |
| `[Clock]` | `Enabled=0` turns all network access off (after a restart of the program) |
| `[Windows]` | Window positions |

Bad values fall back to the default.

## Safe to use

The tools never interact with the game:

- **No input:** nothing sends keys or clicks to PokeMMO. No macros.
- **No reading:** nothing reads the game's memory, screen pixels or network traffic, and nothing changes its files.
- The grid is a separate, transparent, click-through window drawn on top of your screen. The timers only count time.
- The music volume buttons skip the game's own audio.
- **Start with Windows** is off unless you tick it in the tray menu. It only adds or removes a shortcut in your Startup folder, which starts the program in the tray without opening the launcher.

**Network:** the timers ask internet time servers (`time.cloudflare.com`, `time.google.com`, `pool.ntp.org`) for the exact time at start-up and every 10 minutes, with an HTTPS fallback to `www.cloudflare.com`. The status line shows the result, e.g. `synced ±20 ms`. Nothing else is sent: no telemetry, no account, no update check. Details in [SECURITY.md](SECURITY.md).

> Not affiliated with PokeMMO, Nintendo or The Pokémon Company. If you are unsure about the rules, check them yourself.

## Verify your download

Windows 10 or 11 (64-bit). The exe is not code-signed yet, so SmartScreen or your antivirus may warn about it; this is common for compiled AutoHotkey programs. To check the file:

- Compare `certutil -hashfile EclipseTools.exe SHA256` with the release's `SHA256SUMS.txt`.
- Check that GitHub built it from this repository: `gh attestation verify EclipseTools.exe --repo AIPHA02/EclipseTools`.

More in [SIGNING.md](SIGNING.md) and [SECURITY.md](SECURITY.md).

## Uninstall

1. Right-click the tray icon and choose **Exit**.
2. If you ever used **Start with Windows**: press `Win+R`, type `shell:startup`, press `Enter` and delete `EclipseTools` there (`ScraggyTools` or `PokeMMO Tools` in older versions).
3. Delete `EclipseTools.exe` and the `Settings.ini` next to it.
4. Delete the folders `%LocalAppData%\EclipseTools` and `%AppData%\EclipseTools`, if they exist. If you used an older version, also delete the folders named `ScraggyTools` or `PokeMMO Tools` in the same two places.

## Code signing policy

The exe is not signed yet. The project is preparing to apply to the SignPath Foundation, which signs open-source programs for free. Who may change, review and approve a release, and the privacy policy, are in the [code signing policy](CODE_SIGNING_POLICY.md).

## Run or build from source

1. Install [AutoHotkey v2](https://www.autohotkey.com) (64-bit).
2. Download this repository and double-click `EclipseTools.ahk`.

To build the exe yourself, compile `EclipseTools.ahk` with Ahk2Exe, AutoHotkey's compiler. `python tools/bundle.py` makes a single flat script in `dist/` if you prefer one file. [CONTRIBUTING.md](CONTRIBUTING.md) explains the project layout and the checks.

## Licence and assets

The code and the pictures, sounds and launcher art in `assets/` are all MIT, see [LICENSE](LICENSE) and [ASSETS.md](ASSETS.md). Changes are listed in [CHANGELOG.md](CHANGELOG.md). Issues and pull requests are welcome.
