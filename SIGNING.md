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
Pick one:
1. **SignPath Foundation** offers free certificates to open-source projects ([signpath.org/foundation](https://signpath.org/foundation)). They review the project first and expect an OSI-approved licence for everything that ships; the non-MIT files listed in `ASSETS.md` may need to be removed or replaced for that.
2. **Azure Artifact Signing** (formerly Trusted Signing) is a paid cloud service from Microsoft. Eligibility depends on country and identity checks.
3. **A code-signing certificate** from a certificate authority (check current prices, and whether it offers a discount for open-source developers). If you get a `.pfx` file, the workflow already signs with it.

### Using a `.pfx` certificate
1. Convert it to text: `certutil -encode mycert.pfx mycert.txt` and copy the base64 text without the `-----BEGIN/END-----` lines.
2. In the repository open **Settings → Secrets and variables → Actions** and add:
   - `SIGN_PFX_BASE64`: the text from step 1
   - `SIGN_PFX_PASSWORD`: the certificate password
3. Push or publish a release. The build signs the exe with SHA-256 and a timestamp and fails if the signature does not verify.

Certificates kept on a hardware token or in a cloud service cannot be exported as a `.pfx`; they need a different signing step.

## SmartScreen and antivirus
Even a signed exe can show a SmartScreen warning until it has built up reputation, which takes downloads and time. Compiled AutoHotkey programs are also flagged by some antivirus products by mistake. If that happens, send the file to the vendor as a false positive; for Microsoft Defender use <https://www.microsoft.com/wdsi/filesubmission>.
