# Code signing policy

This policy covers the Windows release artifacts built from the public
[`AIPHA02/ScraggyTools`](https://github.com/AIPHA02/ScraggyTools) repository. It is published as a
requirement of the [SignPath Foundation](https://signpath.org/) open-source code signing program.

Once the project's SignPath application is approved, released Windows artifacts will carry:

> Free code signing provided by [SignPath.io](https://about.signpath.io), certificate by [SignPath Foundation](https://signpath.org).

The certificate is issued to SignPath Foundation, so Windows shows **SignPath Foundation** as the
verified publisher.

## Signed artifacts (scope)

Only this file, built by the release workflow, is signed:

- `PokemmoTools.exe`

`SHA256SUMS.txt`, the build attestation and the source archives are not code and are not signed.

## Source and build

- Signed artifacts are built only by GitHub Actions (`.github/workflows/release.yml`) on
  GitHub-hosted runners, from the public `AIPHA02/ScraggyTools` repository.
- Releases are built from a version tag (`vX.Y.Z` or `X.Y.Z`). AutoHotkey and the Ahk2Exe compiler are pinned to exact
  versions and verified against a SHA-256; every third-party action is pinned to a commit.
- Each release also carries `SHA256SUMS.txt` and a GitHub build attestation (provenance).

## Team and roles

| Role | Who | What they may do |
|---|---|---|
| Author | Yugi ([@AIPHA02](https://github.com/AIPHA02)) | Change the source code. |
| Reviewer | Yugi ([@AIPHA02](https://github.com/AIPHA02)) | Review and merge every change proposed by someone else. |
| Approver | Yugi ([@AIPHA02](https://github.com/AIPHA02)) | Approve each signing request in SignPath. |

Anyone can open a pull request. It is only merged after a review, which also covers the build scripts
and the workflow.

Every signing request is reviewed and approved by the project owner before a signature is issued.

## Privacy policy

The program collects no personal data and has no telemetry, no account and no update check.

It makes one kind of network connection by itself: to keep the timers exact, it asks internet time
servers for the current time. It does so when it starts, every 10 minutes, after the PC wakes up or its
clock is changed, again after a failed try, and when you sync by hand. It asks `time.cloudflare.com`,
`time.google.com` and `pool.ntp.org`, and falls back to `https://www.cloudflare.com/cdn-cgi/trace`.
The program adds no personal information to the request, but the server sees your IP address, as with
any internet connection. The operators' own policies apply: [Cloudflare](https://www.cloudflare.com/privacypolicy/),
[Google](https://policies.google.com/privacy), [NTP Pool](https://www.ntppool.org/).

To turn this off, put `Enabled=0` under `[Clock]` in `Settings.ini` (add the section if it is missing)
and restart the program. The file is next to the exe, or in `%AppData%\PokeMMO Tools` if that folder is
read-only. The timers then use your PC's clock.

## Third-party components

The exe contains the [AutoHotkey v2](https://github.com/AutoHotkey/AutoHotkey) runtime (the Ahk2Exe
base), which is open source under GPL-2.0. The project's own code and everything in `assets/` are MIT;
see [ASSETS.md](ASSETS.md). The program contains no proprietary components. Some README screenshots in
`docs/images/` show PokeMMO's graphics, which belong to their owners and are not part of the program.

## Contact

Open an issue on [the repository](https://github.com/AIPHA02/ScraggyTools/issues).
