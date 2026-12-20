<!--
Store listing text, English (United States). Paste each block into the Partner Center field of the same name.
Every claim comes from README.md and src/. Character counts are of the text inside each block (Python len()).

Field limits checked on 2026-12-20 against:
- https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/add-and-edit-store-listing-info
  (Description 10,000; What's new 1,500 and blank on a first submission; Product features up to 20, max 200 each,
  no own bullets; Short description 1,000, only the first 270 shown in some views; no HTML, code or URLs in Description)
- https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msi/create-app-submission
  (Keywords: 7 terms, 40 characters each, 21 unique words in total; Copyright and trademark info 200;
  license terms 10,000; Developed by 255. The MSIX checklist page lists the same fields but no numbers:
  https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/create-app-submission)
- https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/reserve-your-apps-name
  (name up to 256 characters; no trademarked names; no emojis or unsupported special characters)
- https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/support-info
  (Support contact info: a URL or an email address; Privacy policy: URL or text)
-->

# Store listing: en-us

## Product name

Up to 256 characters. The name is reserved in Partner Center (New product, MSIX or PWA app, Check availability)
and must match the DisplayName in the package's AppxManifest.xml.

`EclipseTools` (12 characters), chosen by Yugi on 2026-12-20.

It contains no Pokémon name and no "PokeMMO". Whether it is still free can only be checked in Partner Center.

Note: the program's own name, **ScraggyTools**, contains the Pokémon name *Scraggy*. That is why the Store name
must be different. The app itself still shows "ScraggyTools" in its window titles, tray tooltip and file name.

## Short description

Characters: 254 (limit 1,000; keep under 270, because some views show only the first 270)

```text
Unofficial helpers for PokeMMO breeders: a click-through grid for the PC box, an egg timer synced to the server tick, a one-hour honey tree timer and music buttons. Not affiliated with the game or its makers. It never reads, changes or controls the game.
```

## Description

Characters: 2402

```text
This app is an unofficial companion tool for PokeMMO, a separate free game, and is not affiliated with PokeMMO, Nintendo, Game Freak or The Pokémon Company; it never reads, changes or controls the game.

It puts four small helpers for breeding and honey routes into one tray app: a grid overlay, an egg timer, a honey tree timer and music buttons. It does not read the game's memory, screen or network traffic, and sends it no clicks; the only keys it sends are the standard media keys when you use its music buttons.

Grid Overlay
A click-through 10 by 6 grid over the PC box, plus a frame on the Breed button. Use Fit on screen to drag and resize it into place, or pick the corners with the mouse. Keep one layout per screen resolution or UI scale as a profile, share a layout as one line of text, and set the line width and opacity. A hotkey (F9 by default) shows and hides the grid. The game needs to run in windowed or borderless mode.

Egg Timer
Eggs hatch on a server tick, always at the same second of the minute. Press Hatched now the moment an egg hatches to set that second, then press Start hatching once. You hear a sound a few seconds before each hatch and a different one at the hatch, and every new cycle starts by itself. The timer keeps time with internet time servers. It supports eggs that hatch in 5 ticks or in 4 ticks, counts the eggs you hatched, and can warn you before you reach your egg goal. Start hatching and Missed tick have hotkeys (F2 and F3 by default).

Honey Tree Timer
Press Start when you put honey on the first tree of your route. The timer runs for exactly one hour, with an optional early warning 0 to 30 minutes before. It keeps running when you close the window or the app.

Music buttons
Both timers have buttons for previous, play or pause, next, and volume. They work with Spotify, a browser or any other player. The volume buttons change only the app that is playing; the game's audio and the Windows volume stay as they are.

Also
Every sound can be replaced with your own WAV or MP3 file. Both timers have a compact view and can stay on top of the game. Windows reopen where you left them. Hover the tray icon to see your running timers.

Privacy
No account and no telemetry. To keep exact time, the timers ask public internet time servers for the time at start-up and every 10 minutes. Nothing else is sent.

Free and open source under the MIT License.
```

## Product features

One line per feature box (no bullets). 19 features; the longest is 56 characters.

```text
Click-through 10 by 6 grid over the PC box
Frame on the Breed button
Fit on screen: drag and resize the grid into place
One grid layout per screen resolution or UI scale
Share a grid layout as one line of text
Egg timer synced to the server tick
Sound before each hatch and a different one at the hatch
5-tick and 4-tick hatching modes
Egg counter with a goal and hatch warnings
Hotkeys for Start hatching and Missed tick
One-hour honey tree timer with an optional early warning
Music buttons for Spotify, browsers and other players
Volume buttons change only the app that is playing
Use your own WAV or MP3 sounds
Compact view and Pin on top for both timers
Lives in the tray; hover it to see running timers
No account and no telemetry
Never reads, changes or controls the game
Free and open source (MIT License)
```

| # | Feature | Characters |
| --- | --- | --- |
| 1 | Click-through 10 by 6 grid over the PC box | 42 |
| 2 | Frame on the Breed button | 25 |
| 3 | Fit on screen: drag and resize the grid into place | 50 |
| 4 | One grid layout per screen resolution or UI scale | 49 |
| 5 | Share a grid layout as one line of text | 39 |
| 6 | Egg timer synced to the server tick | 35 |
| 7 | Sound before each hatch and a different one at the hatch | 56 |
| 8 | 5-tick and 4-tick hatching modes | 32 |
| 9 | Egg counter with a goal and hatch warnings | 42 |
| 10 | Hotkeys for Start hatching and Missed tick | 42 |
| 11 | One-hour honey tree timer with an optional early warning | 56 |
| 12 | Music buttons for Spotify, browsers and other players | 53 |
| 13 | Volume buttons change only the app that is playing | 50 |
| 14 | Use your own WAV or MP3 sounds | 30 |
| 15 | Compact view and Pin on top for both timers | 43 |
| 16 | Lives in the tray; hover it to see running timers | 49 |
| 17 | No account and no telemetry | 27 |
| 18 | Never reads, changes or controls the game | 41 |
| 19 | Free and open source (MIT License) | 34 |

## Keywords

7 terms, 10 unique words in total (limit 21), no trademarks. One term per box.

```text
breeding grid
egg timer
honey timer
grid overlay
hatch timer
tick timer
media buttons
```

| Term | Characters |
| --- | --- |
| breeding grid | 13 |
| egg timer | 9 |
| honey timer | 11 |
| grid overlay | 12 |
| hatch timer | 11 |
| tick timer | 10 |
| media buttons | 13 |

## What's new in this version

Leave this field **empty** for the first submission (Microsoft's instruction). For later updates, paste the
matching CHANGELOG.md entry in plain sentences, up to 1,500 characters. Draft for the first update after launch:

Characters: 160

```text
First version in the Microsoft Store. Start with Windows in the tray menu opens the Startup apps page in Windows Settings, where you can turn the app on or off.
```

## Copyright and trademark info

Characters: 188 (limit 200)

```text
Copyright (c) 2026 Yugi. MIT License. Pokémon is a trademark of Nintendo, Game Freak and The Pokémon Company. PokeMMO belongs to its owners. Not affiliated with or endorsed by any of them.
```

## Support contact info

Characters: 46

```text
https://github.com/AIPHA02/ScraggyTools/issues
```

## Privacy policy URL

Characters: 60

```text
https://github.com/AIPHA02/ScraggyTools/blob/main/PRIVACY.md
```

## Developed by

Characters: 4 (limit 255)

```text
Yugi
```

## Additional license terms

Characters: 1200 (limit 10,000). The full MIT text, as in LICENSE, so the copyright and permission notice
travel with the app as the licence asks.

```text
This app is free and open source under the MIT License. Source code and licence: https://github.com/AIPHA02/ScraggyTools/blob/main/LICENSE

MIT License

Copyright (c) 2026 Yugi

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
```
