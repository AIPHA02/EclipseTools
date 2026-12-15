# Guide for agents working on PokeMMO Tools

Read this before changing anything. It applies to every agent: AI assistants and people.

## The project in one paragraph

A Windows program (AutoHotkey v2, compiled with Ahk2Exe) with a launcher and four tools:
Grid Overlay, Egg Timer, Honey Tree Timer, Subway Surfers, plus media buttons inside the two timers. It is built as two exes from the
same code: `PokemmoTools.ahk` (`MEDIA_ENABLED := true`) and `PokemmoTools-NoMedia.ahk` (`false`: no music
buttons in the timers and no media hotkeys). Both use the same four-row launcher picture. Every
change must work in both. Owner: Yugi
(GitHub `AIPHA02`). The plan lives in `ROADMAP.md`; the history in `CHANGELOG.md`.

## Hard rules

1. **Never interact with the game.** No sending keys or clicks to PokeMMO, no reading its memory,
   pixels, screenshots or network traffic, no macros, no changing its files. A feature that needs
   any of this is not built. The media volume code must keep skipping the game's audio.
2. **Commits** are authored as `Yugi <AIPHA02@users.noreply.github.com>`. No `Co-Authored-By`,
   no AI or session trailers, and no personal email address anywhere in the repo or history.
3. **Assets:** only add pictures, sounds or video the owner made or has the rights to.
   No new drawings or icons of known copyrighted characters, mascots or logos, and never redraw or
   re-render the existing ones. Current exceptions chosen by the owner, listed honestly in `ASSETS.md`:
   the fan drawing in the launcher pictures, the icon (official artwork; to be replaced with an original)
   and the Subway Surfers clip. `tools/make_background.py` only redraws the rows of the launcher pictures;
   it copies the drawing's pixels unchanged from the current picture and never redraws it. Run it only
   when the rows change (each run saves the JPEG once more).
4. **Releases** are made by Yugi in the GitHub web interface. Agents never create or move tags.
5. **Never publish untested changes as a release.** Everything goes to `main` first, which builds
   the `nightly` test release, and Yugi tests it.

## Roles

| Role | Does | Doesn't |
| --- | --- | --- |
| **Planner** | Picks the next roadmap item, writes a short plan: what changes, which files, what the user sees, how to test it. | Write code. |
| **Builder** | Implements one roadmap item on its own branch, runs the checks, updates README and CHANGELOG. | Change things outside the item. |
| **Reviewer** | A fresh agent that has not seen the build. Reads the diff against the checklist below and reports concrete defects (file:line, what breaks, fix). | Edit files. |
| **Rules checker** | For anything touching input, hotkeys, overlays or other programs: checks it against Hard rule 1 and PokeMMO's Code of Conduct. | Give legal advice. |
| **Release helper** | Writes the release notes and the steps for Yugi (release link, description). | Publish or tag. |

Small items can be done by one agent playing Planner and Builder; the Reviewer is always separate.

## pstack (agent workflow skills)

This repo uses [pstack](https://github.com/michael-denyer/pstack-claude), the Claude Code port of Lauren Tan's
pstack: a set of workflow skills that make agents plan, build, review and verify in a fixed order.
`.claude/settings.json` registers its marketplace and enables it for this project. Claude Code offers it
once the folder is trusted; if it only says the plugin "isn't installed", run:

    claude plugin install pstack@pstack-claude --scope project

Start any task with `poteto-mode` ("Use poteto-mode to ..."): it picks the playbook. The roles above map
onto its skills like this:

| Role / step | pstack skill |
| --- | --- |
| Planner | `poteto-mode` (it routes planning work to `architect` when a change crosses functions) |
| Builder, several items at once | `swarm` (parallel builders) or `arena` (competing attempts, best one wins) |
| Reviewer | `interrogate` (a fresh, sceptical review of the diff) |
| Investigating a bug | `how` / `why` |
| Cleanup after a feature | `unslop` |
| Decision trail for Yugi | `show-me-your-work` |

This file wins over pstack wherever they differ: the hard rules, the two editions, the checks below and
"Yugi releases" stay as they are. pstack's tests and measurements step maps to `tools/check_static.py`
plus the CI build, because AutoHotkey can't run on the agents' Linux machines. Yugi's testing of the
nightly is the runtime check.

## Workflow for one roadmap item

1. **Plan:** Planner writes the plan in the pull request description or an issue.
2. **Build:** Builder works on a branch named after the item, e.g. `feature/grid-drag-setup`.
3. **Check:** run every check below. Fix until clean.
4. **Review:** a fresh Reviewer reads the diff. Fix what it finds; re-review if the fixes were large.
5. **Merge to `main`:** this builds the `nightly` test release automatically.
6. **Test:** Yugi tests the nightly and reports back with screenshots or error text.
7. **Release:** when a few items are tested, the Release helper prepares the notes;
   Yugi publishes the release (`1.1.0`, `1.2.0`, ... and `x.y.1` for small fixes).
8. **Tick it off** in `ROADMAP.md` and move its entry in `CHANGELOG.md` under the new version.

Fixes for an already released version go on a `release-x.y` branch made from its tag,
contain only the fix, and are also applied to `main`.

## Checks before every merge

AutoHotkey can't run on Linux, so most checking is careful reading plus these tools:

- `python tools/check_static.py` says OK: no "ASSUME-LOCAL" flags and no unknown call names that look like ours.
- No line with an odd number of `"` outside comments (a broken string stops the script from loading).
- `python tools/bundle.py` runs without errors.
- After changing anything in `assets/`: `python tools/embed_assets.py`, then `python tools/check_embedded.py` says OK
  (the base64 in `src/embedded/` decodes to the files in `assets/`).
- After changing the launcher picture or rows: the fractions in `src/Launcher.ahk` match
  `tools/make_background.py` (pixel values divided by 960 wide and 1280 high).
- The GitHub Actions build on `main` is green. It runs `tools/check_static.py`, `tools/check_embedded.py`
  and AutoHotkey's own `/Validate` syntax check before compiling, so a script that wouldn't load fails the build.

## Reviewer checklist

- Every function that assigns a global declares it with `global` first.
- Gui event callbacks have the right parameters (`*` is fine); a Close handler that keeps the
  window returns a true value.
- Settings read from `Settings.ini` are validated (numbers clamped, bad values replaced).
- New hotkeys go through `BindHotkey` / `IsHotkeyAvailable` and can be left empty.
- No new code path sends input to the game window. No blocking `Sleep` in timers.
- Window commands (`WinExist`, `WinGet*`, `SendMessage`, ...) with `"ahk_id " hwnd` don't find hidden windows
  (DetectHiddenWindows is off). For a window that may not be shown yet, use `DllCall` with the handle.
- Window layouts: content sits at x 20..340, inside the cards' 8 px margins; no overlapping controls,
  and nothing clips at 100 %, 125 % and 150 % display scaling.
- User-facing text is short, plain English, and consistent with the README.

## Code style

- AutoHotkey v2 only. One tool per file in `src/`; shared helpers in `src/Common.ahk`.
- Use the palette constants (`UI_BG`, `UI_TEXT`, `ACCENT`, ...) and the helpers
  (`NewWindow`, `CanvasCard`, `AddSection`, `AddLabel`, `AddButton`, `SetButtonEnabled`, `SetButtonTip`,
  `AddCompactToggle`, `AddPiPToggle`, `ShowRemembered`).
- Comments explain *why*, in plain English. Keep functions short.
- Settings keys go in their tool's section of `Settings.ini` and are documented in the README.

## Useful places

- `.github/workflows/release.yml`: build, checksums, attestation, nightly and tag releases.
- `src/Startup.ahk`: start order, tray menu. Must stay the last include.
- `docs/images/`: screenshots for the README.
