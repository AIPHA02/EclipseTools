# Changelog

All notable changes. The format follows [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

## [3.2.0] - 2026-12-21
### Changed
- **New name: EclipseTools** (before: ScraggyTools, which contains a Pokémon name). The file is now `EclipseTools.exe`, and the GitHub version and the Microsoft Store version have the same name. Close the old program (tray icon, **Exit**), put the new exe in the same folder as the old `ScraggyTools.exe` and your settings, egg count and **Start with Windows** carry over; then delete the old exe.
### Added
- Groundwork for a Microsoft Store version (`store/`, `tools/make_store_folder.py`); it isn't published. In it, **Start with Windows...** opens Windows' own Startup apps page, **Show settings file** opens the folder where Windows keeps its Settings.ini, and the sound picker starts in Documents. Nothing changes in the normal exe.
- The build on GitHub also makes the Store package (artifact *EclipseTools-Store*, not part of any release). `STORE.md` explains the submission step by step; the listing text, age-rating answers and screenshots are in `store/`, the privacy policy in `PRIVACY.md`.

## [3.1.0] - 2026-12-19
### Changed
- **New name: ScraggyTools** (before: PokeMMO Tools). The file is now `ScraggyTools.exe`. Close the old program (tray icon, **Exit**), put the new exe in the same folder as the old `PokemmoTools.exe` and your settings, egg count and **Start with Windows** carry over; then delete the old exe.
- Launcher picture: the grid lines behind the ring are a little easier to see.
- Licence: `LICENSE` and the exe's file properties now say that the project's own code, pictures and sounds are all MIT. They still named pictures and a video that were removed in 2.0.4 and 3.0.1.
- README: how to uninstall, and the code signing policy with a privacy policy.

## [3.0.2] - 2026-12-19
### Fixed
- Timer alerts: the title bar flash can be seen now. On Windows 11 the title bar switches between blue and black for the 3 seconds, also while the window has the focus (before: only the title text dimmed a little).

## [3.0.1] - 2026-12-18
### Changed
- Timer alerts now flash the window's title bar and the taskbar button for 3 seconds, then stop on their own (before: the taskbar button flashed until you opened the window).
- New launcher artwork, drawn from scratch (`tools/make_hero.py`). Every picture and sound in the build is now MIT, so the project can use open-source code signing.

## [3.0.0] - 2026-12-16
### Changed
- New program icon: a white disc with a flat grid and a small ring in the middle, on a blue square. It is drawn from scratch (`tools/make_icon.py`), so it is MIT like the code.
- Version number: 3.0.0 is the first release since 2.0.5 and has no other code changes. The jump marks the end of the icon back-and-forth below.

## [2.0.5] - 2026-12-16
### Changed
- The program icon was the old one again. Some antivirus scanners flagged that icon as suspicious (a machine-learning false positive), so 3.0.0 replaces it. Please use 3.0.0 instead of 2.0.5.

## [2.0.4] - 2026-12-16
### Changed
- **Subway Surfers is gone:** the launcher row, the tray entry and the video window. The launcher has three rows now (and is a little shorter). The program no longer starts a browser or watches the mouse for it.
- New icon (an original grid symbol on a blue square). The launcher keeps the author's drawing in its top card; the launcher picture is rebuilt with three rows.

### Fixed
- Egg Timer: the hover tips on the Goal and Warnings labels now show.

## [2.0.3] - 2026-12-16
Also covers 2.0.0 to 2.0.2.
### Added
- Starting the program a second time no longer closes the copy that is running (a running egg cycle would be lost): it shows that copy's launcher instead.
- Tray icon: a click opens the launcher; its tooltip shows running timers, e.g. "PokeMMO Tools · Egg 3:12 · Honey 41:05".
- Tray menu: **Show grid**, **Start / Clear honey timer**, **Start with Windows** (off by default; adds or removes a shortcut in the Startup folder) and **Reload settings**.
- Launcher: keyboard use. `Tab` / arrow keys move between rows (an accent bar marks the row), `Enter` or `Space` opens it.
- Egg Timer: **Hatch warnings** (0-5, default 2): one warning per hatch before the goal. The hatched count is saved across restarts; **Reset** is a button and asks "Sure?" from 16 eggs on. The Egg hotkeys work from program start, also while the window is hidden.
- Honey Tree Timer: an optional **Start key** hotkey. Media hotkeys can be reloaded from the tray without a restart.
- Grid Overlay: the toggle key is set by clicking the box and pressing the key; it is global (works in every window and also reaches the program in focus).

### Changed
- Grid Overlay: the **Works everywhere** option is gone; the toggle key is always global. Start with Windows starts the program in the tray (shortcut argument `/tray`).
- Hotkeys: any key can be used. The egg, honey and grid keys are global and also reach the program in focus, so no `~` is needed and a plain letter still types.
- Sound rows have roomier buttons and show the full file name on hover.
- The launcher's X hides it to the tray instead of quitting. **Exit** in the tray menu quits (and asks first while a timer runs).

### Fixed
- "Hatched now" pressed offline is corrected by the clock's error as soon as the first sync lands.
- Egg Timer: goal and warnings share one row, so the window fits a 1080p screen at 125 % again.
- Offline, the clock retries no longer freeze the program on a network lookup; a PC clock change during a sync no longer applies a stale offset.
- Egg goal warnings with small goals, and an undone hatch no longer leaves its warning behind. "Hatched now" works offline.
- Grid toggle-key box: Tab is never recorded and the keyboard is never trapped.

## [1.4.0] - 2026-12-15
### Changed
- The heads-up, hatch and honey sounds play once instead of twice.
- Egg Timer: **Restart cycle** is now called **Start hatching**: press it once after the first 8 eggs are in your incubator; after that each cycle starts by itself. Your hotkey (F2) stays the same.
- A slightly more modern look: buttons light up under the mouse and dim while pressed, input fields show which one has the focus, launcher rows react to hover and clicks.
- Egg Timer: evenly spaced buttons that line up with the card edges, a thinner progress bar, tidier rows, larger help text under Tick second.
- Honey Tree Timer: same spacing as the Egg Timer, a tidier Warn row, and a ready tree shows when it respawned. The window is smaller.
- Grid Overlay window: clearer groups, column titles above their fields, Fit on screen under Pick area, Launch as the main button.
- Music buttons: two groups (track, volume), a wider play/pause, shorter tips; the volume tip shows e.g. "Spotify 45 %".
- Subway Surfers: round corners and a thin border on Windows 11.
- Launcher: a double-click opens a tool once (it no longer starts and stops the clip).
- Egg Timer: the session counter counts eggs (8 per hatch) and is shown at the top of the compact view, e.g. "580 eggs hatched".
- Egg Timer: a custom goal in eggs (Cycle card, default 600, 0 = off). The compact view shows "580 / 600 eggs", and a warning sound plays 16 eggs (two hatches) before the goal, with "2 egg hatches left" shown at the top for 8 seconds.
- README rewritten to be quicker to scan.

### Fixed
- A window no longer opens with the text of its first field selected.
- Egg Timer: long hotkey names no longer get cut off on the buttons.

## [1.3.0] - 2026-12-15
### Fixed
- The volume slider now really sets the volume of every alert, also on Windows editions where the old method didn't work (it played at full volume). It updates while you drag it.
- The egg tick sound plays: it is no longer skipped where the old volume method didn't work, and it's louder (60 % of the volume instead of 25 %, never rounded to silence).
- A honey timer started before the first clock sync is no longer lost.
- Subway Surfers hooks the mouse only while its video window exists.
- A hidden grid stays hidden when you switch profiles or save.
- Alerts no longer get quieter when a tick plays during them.
- Honey Tree Timer: the Warn field is hidden in compact view.
- Egg Timer: a hatch is still announced if the timer was held up for a few seconds (up to 30 s late); a tick missed during sleep no longer plays late; the last tick before the hatch is no longer silent with a long heads-up.
- Egg Timer: "Hatched now" takes your reaction time into account (half a second), and works offline too (with a note that the PC clock is used).
- Egg Timer: changing the method after a hatch keeps the hatch on the right tick; the progress bar starts at 0.
- Atomic clock: no repeated freezes while DNS is slow or offline, the time stays right when Windows corrects the PC clock, and the web fallback is more precise.
- Grid Overlay: Rename, Paste and Copy update the grid on screen; the close note doesn't name a toggle key that isn't set.

### Added
- For contributors: the repo enables the pstack agent workflow skills for Claude Code (`.claude/settings.json`), mapped onto the roles in `AGENTS.md`.

### Changed
- One exe again: `PokemmoTools-NoMedia.exe` is gone; `PokemmoTools.exe` has everything.
- The separate Media Controls window and its launcher row are gone: the music buttons live in the Egg Timer and the Honey Tree Timer, and media hotkeys are set in `Settings.ini` (`[Media]`). The launcher is back to four rows.

## [1.2.0] - 2026-12-15
### Added
- Compact view for the Honey Tree Timer (just the countdown) and Media Controls (just the play buttons), like the Egg Timer's.

### Changed
- New iOS-style look: rounded cards on black with section titles, flat pill buttons (the main action in blue), thin large timer numbers, iOS colours, and a launcher list with coloured icons. On Windows 11 the title bar matches and the corners are round.

## [1.1.0] - 2026-12-14
### Added
- Two versions per release: `PokemmoTools.exe` with Media Controls and `PokemmoTools-NoMedia.exe` without them.
- Media Controls: play/pause, next and previous track for Spotify, YouTube in a browser and other players, and their volume and mute (only the playing app, never the game or the Windows volume). Optional global hotkeys that also work inside the game.
- A small media strip in the Egg Timer (also in compact view) and the Honey Tree Timer.
- Grid Overlay: **Fit on screen** lets you drag the grid and the Breed frame into place (move, resize by edges or corners) instead of typing numbers. Enter saves, Esc cancels.
- Grid Overlay: line width (1–6 px) and opacity (20–100 %) per profile, with a **Reset** button. Share codes carry them as `PMTGRID2`; old `PMTGRID1` codes still import.
- Grid Overlay: works on every monitor, also left of or above the main one; Launch warns when a grid is on no screen.
- Egg Timer: the **Missed tick** button has a short explanation and a tooltip.

### Changed
- Only one copy of the program runs at a time, also across the two versions.
- The tray menu's Exit asks first while a timer is running, like the launcher's X.
- The atomic clock re-syncs after Windows changes the PC clock or wakes from sleep, retries a failed sync after 30 seconds, and never freezes the program while it waits for the web fallback.
- Re-aligning a running egg cycle (first clock sync, new tick second or method) keeps the ticks that already passed.

### Fixed
- Changing a hotkey to the same key written another way (`F9` → `~F9`, `^!a` → `!^a`) no longer switches it off.
- Windows saved on a second monitor reopen there instead of being pulled onto the main one.
- The launcher no longer uses more memory every time it is resized.
- A volume of 0 % really is silent; long custom sounds are no longer cut off by the repeat.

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
- Closing the egg or honey window (X) hides it from the taskbar; the timer keeps running. Minimize keeps it in the taskbar.
- The grid toggle key defaults to F9 for new installs (saved keys are kept).
- Files the program unpacks now live in `%LocalAppData%\PokeMMO Tools` and are rewritten at every start.
- The build pins its tools to exact versions and verifies their checksums.

### Fixed
- Smoother dragging of the Subway Surfers window, a sharper video and launcher picture.
- Several timing edge cases in the egg timer after sleep or clock corrections.
- Hand-edited or invalid settings can no longer break the grid.

[Unreleased]: https://github.com/AIPHA02/EclipseTools/compare/1.4.0...HEAD
[1.4.0]: https://github.com/AIPHA02/EclipseTools/compare/1.3.0...1.4.0
[1.3.0]: https://github.com/AIPHA02/EclipseTools/compare/1.2.0...1.3.0
[1.2.0]: https://github.com/AIPHA02/EclipseTools/compare/1.1.0...1.2.0
[1.1.0]: https://github.com/AIPHA02/EclipseTools/compare/1.0.1...1.1.0
[1.0.1]: https://github.com/AIPHA02/EclipseTools/compare/1.0.0...1.0.1
[1.0.0]: https://github.com/AIPHA02/EclipseTools/releases/tag/1.0.0
