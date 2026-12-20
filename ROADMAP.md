# Roadmap

Small steps, one at a time. Each item is one branch, one test build, one check by Yugi.
Tick an item off (`[x]`) when it is in a release. New ideas go to the bottom of **Ideas**,
not into a phase, until we decide to do them.

Priority: **P1** = next up, **P2** = soon, **P3** = when there's time.
Size: **S** = an evening, **M** = a few evenings, **L** = a project.

## Phase 0: Finish what's open (owner: Yugi, on GitHub)

- [x] Publish release **1.0.1** from branch `release-1.0` (the "Missed tick" rename).
- [x] Test the nightly (tested by Yugi, released as 1.3.0).
- [x] Test the nightly (alerts play once; **Start hatching** button name) and release it.
- [x] Check that the tool is OK to share. *(confirmed by Yugi, 2026-12-19)*
- [x] Delete the old tags `v1.0.0` and `v1.0.2` (their commits contain old metadata).
- [ ] GitHub settings: "Keep my email addresses private" and "Block command line pushes that expose my email".
- [ ] Forum post: download link to `releases/latest`, add the breeding screenshot.

## Phase 1: Safety net

The program can't be run where it's written, so every check that catches mistakes earlier is worth a lot.

- [x] **P1 S: Syntax check in the build.** *(done, tested with a deliberately broken script)* CI runs `AutoHotkey64.exe /Validate dist\EclipseTools.ahk`
      (or the source) before compiling, so a typo fails the build instead of the user's start.
- [x] **P1 S: Static checks in CI.** Run `tools/check_static.py` on every push. *(done)*
- [x] **P1 S: Release Media Controls** as 1.1.0. *(1.1.0 and 1.2.0 published; since 1.3.0 they are music buttons inside the two timers)*
- [ ] **P2 S: Error log.** Unexpected errors go to `%LocalAppData%\EclipseTools\error.log`
      (time, version, message, line) instead of only a dialog, so bug reports can include it.
- [ ] **P2 S: About window.** Version, links to GitHub, the README and "Report a bug"
      (opens a pre-filled GitHub issue with version and Windows version).

## Phase 2: Easier start

- [ ] **P1 M: First-run guide.** On the very first start, three short steps: set the tick second,
      fit the grid, pin the egg timer. Can be skipped and reopened from the launcher.
- [ ] **P2 S: Update notice.** Once a day, look at GitHub's latest release; if it's newer, show
      "Version x.y is available" with a link. Opt-out in settings. Never downloads anything by itself.
- [ ] **P2 S: Settings backup and reset.** Buttons to export / import `Settings.ini` and to reset one tool.

## Phase 3: Grid Overlay

- [x] **P1 M: Fit the grid by dragging.** *("Fit on screen", shipped in 1.1.0)*
- [ ] **P2 S: Built-in profiles** for common resolutions (1920×1080, 2560×1440 at common UI scalings),
      collected from users' share codes.
- [x] **P2 S: Line thickness and opacity** settings. *(shipped in 1.1.0)*
- [x] **P3 S: Second monitor** check. *(shipped in 1.1.0)*

## Phase 4: Egg Timer

- [ ] **P2 S: Eggs per hour** next to "Hatched this session".
- [ ] **P2 M: Mini overlay.** An optional small, click-through countdown on top of the game
      (like the grid), for people who don't want a window.
- [ ] **P3 S: Sound packs.** A few built-in sound choices besides picking your own file.

## Phase 5: Media buttons

- [ ] **P2 S: Show the controlled app** (e.g. "Spotify") in the music buttons' tooltip.
- [ ] **P3 S: Optional:** let the keyboard's volume knob change the playing app instead of Windows.
- [ ] **P3 L: Optional Spotify Premium mode** (Spotify's Web API, needs login). Only if people ask for it.

## Phase 6: Project

- [ ] **P1 S: Fresh screenshots** after each release with visible changes (`docs/images/`).
      `egg-timer.png` and `honey-timer.png` are from 2026-12-15 (before the polish round, so a few
      pixels differ). Missing: the **Fit on screen** setup.
- [ ] **P3 M: Code signing**, so Windows SmartScreen stops warning (see `SIGNING.md`; free for open source
      through SignPath Foundation; they ask for proof that the project is known, so the forum post comes first).
- [ ] **P2 M: Microsoft Store version.** Free, and Microsoft signs it. The program runs as a Store app (tested 2026-12-20).
      Ready on the branch: package build, listing, privacy policy, screenshots, guide (STORE.md). Store name: EclipseTools.
      Open: Yugi's Store account and name reservation, the four GitHub variables, the first real build, submitting.
- [ ] **P3 S: German translation** of the windows and the README.

## Ideas (not planned yet)

- Remember the window layout per monitor setup.
- A "breeding session" mode that opens the grid and the egg timer (with its music buttons) together.

## Never

These would break PokeMMO's rules or the project's promise, so they are never added:
anything that sends keys or clicks to the game, reads the game's memory, screen pixels or network
traffic, repeats inputs (macros), or changes the game's files.
