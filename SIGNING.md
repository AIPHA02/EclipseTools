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

1. **SignPath Foundation (free, automatic).** Free certificates for open-source projects. The certificate is issued to SignPath Foundation, so Windows shows *SignPath Foundation* as the publisher. The project needs an OSI-approved licence and no proprietary components, two-factor login on GitHub and SignPath, an automated build, at least one release, and a published code signing policy. All of these are in place — the licence is MIT, every asset is MIT (see `ASSETS.md`), and the policy is in [CODE_SIGNING_POLICY.md](CODE_SIGNING_POLICY.md). See **Applying to SignPath Foundation** below. After approval the workflow gets one extra step that sends the exe to SignPath and takes the signed file back.
2. **Azure Artifact Signing** (formerly Trusted Signing). Microsoft's managed service, roughly $10 a month at the time of writing. It needs an Azure subscription and an identity check; check that your country and an individual developer are supported. Works with GitHub Actions.
3. **A commercial certificate with a cloud signing service** (for example SSL.com's eSigner for individuals) also signs from GitHub Actions.
4. **A certificate on a token or in the cloud that cannot be used from CI** (for example Certum's open-source certificate). Download the exe from the release, sign it on your own PC with `signtool`, and upload the signed file in place of the original. The attestation and checksum then describe the unsigned build, so publish a new checksum.

### Applying to SignPath Foundation

Already done in the repo (no action needed):
- MIT licence and all-MIT assets (`LICENSE`, `ASSETS.md`); no proprietary components.
- Automated build on GitHub Actions and a release history.
- A published code signing policy: [CODE_SIGNING_POLICY.md](CODE_SIGNING_POLICY.md).

Steps that need the owner's account (only you can do these):
1. Turn on two-factor authentication on your **GitHub** account.
2. Create a **SignPath** account at <https://signpath.io/> and turn on two-factor authentication there too.
3. Apply to the open-source program at <https://signpath.org/apply> and link the `AIPHA02/ScraggyTools` repository.
4. After approval, install/authorise the **SignPath GitHub App** on the repository.
5. In SignPath, note your **organization id**, **project slug** and **signing-policy slug**, and create a CI-user **API token**.
6. In the repository, **Settings → Secrets and variables → Actions**, add the token as `SIGNPATH_API_TOKEN`.
7. Add the signing step to `.github/workflows/release.yml` (template below) and push.

Signing step template (fill in the slugs from your SignPath dashboard; see the action's docs at
<https://github.com/signpath/github-action-submit-signing-request>). It submits the exe that the
build job already uploaded as the `PokemmoTools` artifact and writes the signed file back:

```yaml
  - name: Sign with SignPath
    uses: signpath/github-action-submit-signing-request@<pinned-commit>   # pin to a commit SHA
    with:
      api-token: ${{ secrets.SIGNPATH_API_TOKEN }}
      organization-id: "<your SignPath organization id>"
      project-slug: "ScraggyTools"
      signing-policy-slug: "release-signing"
      github-artifact-id: "<id of the PokemmoTools artifact>"
      wait-for-completion: true
      output-artifact-directory: "signed"
```

The certificate is issued to SignPath Foundation, so every signed release must keep the attribution
line from `CODE_SIGNING_POLICY.md` in its notes.

### Using a `.pfx` certificate
Only works if you have a certificate whose key can still be exported (older certificates, or a test certificate). The workflow signs with it automatically:
1. Convert it to text: `certutil -encode mycert.pfx mycert.txt` and copy the base64 text without the `-----BEGIN/END-----` lines.
2. In the repository open **Settings → Secrets and variables → Actions** and add `SIGN_PFX_BASE64` (the text from step 1) and `SIGN_PFX_PASSWORD`.
3. Push or publish a release. The build signs the exe with SHA-256 and a timestamp and fails if the signature does not verify.

## SmartScreen and antivirus
Even a signed exe can show a SmartScreen warning until it has built up reputation, which takes downloads and time. Compiled AutoHotkey programs are also flagged by some antivirus products by mistake. If that happens, send the file to the vendor as a false positive; for Microsoft Defender use <https://www.microsoft.com/wdsi/filesubmission>.
