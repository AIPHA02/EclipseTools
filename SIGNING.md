# Code signing

**Status: the exe is not signed yet.** A signature needs a certificate issued to a verified person or organisation, and that cannot be created from inside a repository. Everything on the build side is ready, so signing is one setting away once a certificate exists.

## What already protects a download
- The exe is built by GitHub's servers from the tagged commit, never on a personal computer.
- AutoHotkey and the Ahk2Exe compiler are pinned to exact versions and verified against a SHA-256 in `.github/workflows/release.yml`. Third-party actions are pinned to commits.
- Every release carries `SHA256SUMS.txt` and a **build attestation** (provenance signed by GitHub). Verify it with the GitHub CLI:
  ```
  gh attestation verify PokemmoTools.exe --repo AIPHA02/ScraggyTools
  ```
- The exe has a version number, a company name and a product name in its file properties.

## Getting a real signature
Since 2023 certificate authorities no longer hand out a `.pfx` file you can copy around: the private key has to stay on a hardware token or in a cloud service. That decides which routes work for an automatic build:

1. **SignPath Foundation (free, automatic).** Free certificates for open-source projects. The certificate is issued to SignPath Foundation, so Windows shows *SignPath Foundation* as the publisher. The project needs an OSI-approved licence and no proprietary components, two-factor login on GitHub and SignPath, an automated build, at least one release, and a published code signing policy. The launcher drawing and the icon listed in `ASSETS.md` are not MIT, so they would have to be replaced first. After approval the workflow gets one extra step that sends the exe to SignPath and takes the signed file back.
2. **Azure Artifact Signing** (formerly Trusted Signing). Microsoft's managed service, roughly $10 a month at the time of writing. It needs an Azure subscription and an identity check; check that your country and an individual developer are supported. Works with GitHub Actions.
3. **A commercial certificate with a cloud signing service** (for example SSL.com's eSigner for individuals) also signs from GitHub Actions.
4. **A certificate on a token or in the cloud that cannot be used from CI** (for example Certum's open-source certificate). Download the exe from the release, sign it on your own PC with `signtool`, and upload the signed file in place of the original. The attestation and checksum then describe the unsigned build, so publish a new checksum.

### Using a `.pfx` certificate
Only works if you have a certificate whose key can still be exported (older certificates, or a test certificate). The workflow signs with it automatically:
1. Convert it to text: `certutil -encode mycert.pfx mycert.txt` and copy the base64 text without the `-----BEGIN/END-----` lines.
2. In the repository open **Settings → Secrets and variables → Actions** and add `SIGN_PFX_BASE64` (the text from step 1) and `SIGN_PFX_PASSWORD`.
3. Push or publish a release. The build signs the exe with SHA-256 and a timestamp and fails if the signature does not verify.

## SmartScreen and antivirus
Even a signed exe can show a SmartScreen warning until it has built up reputation, which takes downloads and time. Compiled AutoHotkey programs are also flagged by some antivirus products by mistake. If that happens, send the file to the vendor as a false positive; for Microsoft Defender use <https://www.microsoft.com/wdsi/filesubmission>.
