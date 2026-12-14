# Security

## What the program does
- **Network:** it asks time servers for the current time (UDP port 123 on `time.cloudflare.com`, `time.google.com` and `pool.ntp.org`). If that is blocked it asks `https://www.cloudflare.com/cdn-cgi/trace` for the time instead (less precise). Nothing else is sent. There is no telemetry, no account and no update check. You can turn the sync off with `Enabled=0` in the `[Clock]` section of `Settings.ini`, but the egg timer needs the synced clock and will not run without it.
- **Files:** it writes `Settings.ini` next to the program (or into `%AppData%\PokeMMO Tools` if that folder is read-only) and unpacks its sounds and pictures into `%LocalAppData%\PokeMMO Tools`.
- **The game:** it does not read, change or inject anything into PokeMMO, and it does not send keys or clicks. The grid is a transparent window drawn on top of the screen.
- **Hotkeys:** the toggle and timer hotkeys are global while their window is open. They are not passed on to the game unless you start the key with `~`.

## Checking a download
Every release has a `SHA256SUMS.txt` and a GitHub build attestation that proves each exe (`PokemmoTools.exe` and `PokemmoTools-NoMedia.exe`) was built by this repository's workflow from a given commit:

```
gh attestation verify PokemmoTools.exe --repo AIPHA02/ScraggyTools
```

The exe is not yet signed with a code-signing certificate, so Windows SmartScreen may warn about an unknown publisher and some antivirus programs flag compiled AutoHotkey scripts by mistake. See [SIGNING.md](SIGNING.md).

## Reporting a problem
Please use **Security → Report a vulnerability** on the GitHub repository so the report stays private until it is fixed. If that is not available, open an issue without technical details and ask for a private way to send them.
