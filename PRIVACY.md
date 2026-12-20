# Privacy policy

Effective date: 2026-12-20

This policy covers ScraggyTools, a free, open source Windows tray program, in both its normal download
(the exe from GitHub) and its Microsoft Store version.

## The short version

- ScraggyTools collects no personal data.
- It has no telemetry, no analytics, no account and no sign-in.
- It does not send your settings, timers, keystrokes or files anywhere.
- Its only network use is asking internet time servers for the current time (see below).

## What is stored on your PC

ScraggyTools keeps one settings file, `Settings.ini`. It holds what you set in the program: hotkeys, grid
profiles, timer choices and end times, the egg counter, sound choices and volume, window positions, and
the paths of any sound files you pick. It stays on your PC.

- **Normal exe:** `Settings.ini` is next to the exe. If that folder is read-only, it is in
  `%AppData%\ScraggyTools` instead.
- **Microsoft Store version:** the app folder is read-only, so `Settings.ini` is in the app's own storage
  that Windows sets up for it (the `%AppData%\ScraggyTools` location, redirected by Windows into the
  app's package folder).

The program also unpacks its own sound files and launcher picture into `%LocalAppData%\ScraggyTools`
(or the Windows temp folder if that can't be used) so it can play and show them. They contain no personal
data. In the Store version Windows keeps this folder in the app's own storage too. If you turn on "Start with Windows" in the normal exe, it adds a shortcut in your
Startup folder. In the Store version, Windows manages that setting in Settings > Apps > Startup.

If you use the grid "share code" buttons, the program copies a code to your clipboard or reads one from
it, only when you click them.

## Network use

To keep the timers exact, ScraggyTools asks internet time servers for the current time. It does this
when it starts, every 10 minutes, after the PC wakes up or its clock changes, after a failed try, and
when you sync by hand. It contacts `time.cloudflare.com`, `time.google.com` and `pool.ntp.org`, and if
those are blocked it makes two requests to `https://www.cloudflare.com/cdn-cgi/trace`.

The request is a standard time request with no personal information added. As with any internet
connection, the server can see your IP address. Their own policies apply:
[Cloudflare](https://www.cloudflare.com/privacypolicy/),
[Google](https://policies.google.com/privacy), [NTP Pool](https://www.ntppool.org/).

To turn this off, put `Enabled=0` under `[Clock]` in `Settings.ini` (add the section if it is missing)
and restart the program. The timers then use your PC's clock.

## Microsoft Store

If you install from the Microsoft Store, Microsoft may collect information about the download and your use
of the Store, such as install counts, ratings and crash reports. That is handled by Microsoft under the
[Microsoft Privacy Statement](https://privacy.microsoft.com/privacystatement). ScraggyTools itself does
not receive that information.

## Deleting your data

- **Normal exe:** delete `Settings.ini` (next to the exe, or in `%AppData%\ScraggyTools`) and the folder
  `%LocalAppData%\ScraggyTools`. Delete the shortcut in your Startup folder if you added it.
- **Microsoft Store version:** uninstall the app from Settings > Apps. Windows removes the app's own
  storage with it.

Nothing is stored anywhere else, and nothing is sent to us, so there is nothing to request from us.

## Children

ScraggyTools does not collect data from anyone, including children.

## Changes

If this policy changes, the new version is published here with a new effective date.

## Contact

Questions or concerns: open an issue at <https://github.com/AIPHA02/ScraggyTools/issues>.
