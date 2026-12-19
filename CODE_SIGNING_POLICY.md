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
- Builds run from a version tag (`vX.Y.Z`). AutoHotkey and the Ahk2Exe compiler are pinned to exact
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
servers for the current time when it starts and every 10 minutes. It asks `time.cloudflare.com`,
`time.google.com` and `pool.ntp.org`, and falls back to `https://www.cloudflare.com/cdn-cgi/trace`.
The request holds no information about you, but the server sees your IP address, as with any internet
connection. The operators' own policies apply: [Cloudflare](https://www.cloudflare.com/privacypolicy/),
[Google](https://policies.google.com/privacy), [NTP Pool](https://www.ntppool.org/).

To turn this off, set `Enabled=0` in the `[Clock]` section of `Settings.ini`. The timers then use your
PC's clock.

## Third-party components

The build bundles the open-source AutoHotkey v2 runtime (the Ahk2Exe base). All artwork, sounds and
code in this repository are the project's own and MIT-licensed; see [ASSETS.md](ASSETS.md). The
project contains no proprietary components.

## Contact

Open an issue on [the repository](https://github.com/AIPHA02/ScraggyTools/issues).
