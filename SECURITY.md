# Security

## What the program does
- **Network:** it asks time servers for the current time (UDP port 123 on `time.cloudflare.com`, `time.google.com` and `pool.ntp.org`). If that is blocked it asks `https://www.cloudflare.com/cdn-cgi/trace` for the time instead (less precise). Nothing else is sent. There is no telemetry, no account and no update check. You can turn the sync off with `Enabled=0` in the `[Clock]` section of `Settings.ini`; the timers then use your PC clock, which may be a few seconds off. If the Subway clip falls back to Edge or Chrome, that browser may make its own connections.
- **Files:** it writes `Settings.ini` next to the program (or into `%AppData%\PokeMMO Tools` if that folder is read-only) and unpacks its sounds and pictures into `%LocalAppData%\PokeMMO Tools`. If the Subway clip falls back to Edge or Chrome, it also writes a small HTML page there and a browser profile folder at `%AppData%\PokemmoTools\subway`. **Start with Windows** (tray menu, off by default) adds a shortcut named `PokeMMO Tools.lnk` to your Startup folder; ticking it again removes it.
- **The game:** it does not read, change or inject anything into PokeMMO, and it does not send keys or clicks. The grid is a transparent, click-through window drawn on top of the screen. The music volume buttons skip the game's audio.
- **Hotkeys:** the egg timer keys and the media hotkeys (if you set any in `[Media]`) work from the start, the Honey start key (if you set one) too, and the grid toggle key once the grid has been launched. They stay active until you exit. All of them are global and also reach the program in focus, including the game: the program does not swallow them, so a plain letter still types. While you pick grid corners, `Space` and `Esc` don't reach the game either.

## Checking a download
Every release has one exe, `PokemmoTools.exe`, plus a `SHA256SUMS.txt` and a GitHub build attestation.

Compare the checksum with the one in `SHA256SUMS.txt`:

```
certutil -hashfile PokemmoTools.exe SHA256
```

Check that this repository's workflow built the exe from a given commit:

```
gh attestation verify PokemmoTools.exe --repo AIPHA02/ScraggyTools
```

The exe is not yet signed with a code-signing certificate, so Windows SmartScreen may warn about an unknown publisher and some antivirus programs flag compiled AutoHotkey scripts by mistake. See [SIGNING.md](SIGNING.md).

## Reporting a problem
Please use **Security → Report a vulnerability** on the GitHub repository so the report stays private until it is fixed. If that is not available, open an issue without technical details and ask for a private way to send them.
