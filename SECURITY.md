# Security

## What the program does
- **Network:** it asks time servers for the current time (UDP port 123 on `time.cloudflare.com`, `time.google.com` and `pool.ntp.org`). If that is blocked it asks `https://www.cloudflare.com/cdn-cgi/trace` for the time instead (less precise). Nothing else is sent. There is no telemetry, no account and no update check. You can turn the sync off with `Enabled=0` in the `[Clock]` section of `Settings.ini`; the timers then use your PC clock, which may be a few seconds off. If the Subway clip falls back to Edge or Chrome, that browser may make its own connections.
- **Files:** it writes `Settings.ini` next to the program (or into `%AppData%\PokeMMO Tools` if that folder is read-only) and unpacks its sounds and pictures into `%LocalAppData%\PokeMMO Tools`.
- **The game:** it does not read, change or inject anything into PokeMMO, and it does not send keys or clicks. The grid is a transparent, click-through window drawn on top of the screen. The music volume buttons skip the game's audio.
- **Hotkeys:** the grid toggle key works once the grid has been launched, the egg timer keys once the Egg Timer has been opened, and the media hotkeys (if you set any in `[Media]`) from the start. They stay active until you exit. The egg, honey and grid keys also reach the game (the program does not swallow them); the media hotkeys do not, so a real media key never acts twice. While you pick grid corners, `Space` and `Esc` don't reach the game either.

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
