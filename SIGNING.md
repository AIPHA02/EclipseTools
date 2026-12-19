# Code signing

**Status: the exe is not signed yet.** A signature needs a certificate issued to a verified person or organisation, and that cannot be created from inside a repository. The build already signs with a `.pfx` certificate if one is stored as a secret; other routes need a small change to the workflow.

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

1. **SignPath Foundation (free, automatic).** Free certificates for open-source projects. The certificate is issued to SignPath Foundation, so Windows shows *SignPath Foundation* as the publisher. The project needs an OSI-approved licence and no proprietary components, two-factor login on GitHub and SignPath, an automated build, at least one release, and a published code signing policy. It also asks for proof that the project is known and trusted, which is still missing. See **Applying to SignPath Foundation** below.
2. **Azure Artifact Signing** (formerly Trusted Signing). Microsoft's managed service, roughly $10 a month at the time of writing. It needs an Azure subscription and an identity check; check that your country and an individual developer are supported. Works with GitHub Actions.
3. **A commercial certificate with a cloud signing service** (for example SSL.com's eSigner for individuals) also signs from GitHub Actions.
4. **A certificate on a token or in the cloud that cannot be used from CI** (for example Certum's open-source certificate). Download the exe from the release, sign it on your own PC with `signtool`, and upload the signed file in place of the original. The attestation and checksum then describe the unsigned build, so publish a new checksum.

### Applying to SignPath Foundation

Checked against <https://signpath.org/terms> and the form at <https://signpath.org/apply> on 2026-12-19.

| SignPath asks for | State |
|---|---|
| OSI-approved licence, no proprietary parts | Done: `LICENSE`, `ASSETS.md`. |
| Automated build on GitHub-hosted runners, released before | Done. |
| Code signing policy with roles and privacy policy, named on the home page | Done: `CODE_SIGNING_POLICY.md`, README. |
| Uninstall instructions | Done: README. |
| The release page also names the code signing policy and SignPath Foundation | Add it to the release description. |
| Two-factor login on GitHub and SignPath | Owner. |
| **Reputation:** links that show the project is widely used or trusted | **Open.** SignPath does not sign programs "that nobody knows". |

Reputation is a required field in the form. Collect it first: forum thread, reviews or posts by other
people, GitHub stars, download numbers.

Then, only the owner can do these:
1. Turn on two-factor authentication on **GitHub**.
2. Fill in the form at <https://signpath.org/apply>. SignPath creates the account from it.
3. After approval, turn on two-factor authentication on **SignPath**.
4. In SignPath, add the trusted build system **GitHub.com** and link it to the project. Name the
   project `PokeMMO Tools` and restrict the file metadata to that product name: the two must match.
5. Note the **organization id**, **project slug** and **signing policy slug**, and create an **API token**
   for a user who may submit signing requests.
6. In the repository, **Settings → Secrets and variables → Actions**, add the token as `SIGNPATH_API_TOKEN`.

Then add the steps below to the `build` job in `.github/workflows/release.yml`, **before** the *Checksum*
step, so that the checksum and the attestation describe the signed exe. This is an untested template. See
<https://docs.signpath.io/trusted-build-systems/github>.

```yaml
      - name: Upload the unsigned exe for signing
        if: startsWith(github.ref, 'refs/tags/')
        id: unsigned
        uses: actions/upload-artifact@<pinned-commit>
        with:
          name: unsigned-exe
          path: dist/PokemmoTools.exe

      - name: Sign with SignPath
        if: startsWith(github.ref, 'refs/tags/')
        uses: signpath/github-action-submit-signing-request@<pinned-commit>   # v3
        with:
          api-token: ${{ secrets.SIGNPATH_API_TOKEN }}
          organization-id: "<organization id>"
          project-slug: "<project slug>"
          signing-policy-slug: "<signing policy slug>"
          github-artifact-id: ${{ steps.unsigned.outputs.artifact-id }}
          wait-for-completion: true
          wait-for-completion-timeout-in-seconds: 3600
          output-artifact-directory: dist      # replaces the unsigned exe
```

- The upload is a ZIP, so the artifact configuration in SignPath starts with `<zip-file>`.
- Every signing request waits for the owner's approval in SignPath. Raise the job's `timeout-minutes`
  (15 now) above the waiting time.
- Every signed release keeps the attribution line from `CODE_SIGNING_POLICY.md` in its description.

### Using a `.pfx` certificate
Only works if you have a certificate whose key can still be exported (older certificates, or a test certificate). The workflow signs with it automatically:
1. Convert it to text: `certutil -encode mycert.pfx mycert.txt` and copy the base64 text without the `-----BEGIN/END-----` lines.
2. In the repository open **Settings → Secrets and variables → Actions** and add `SIGN_PFX_BASE64` (the text from step 1) and `SIGN_PFX_PASSWORD`.
3. Push or publish a release. The build signs the exe with SHA-256 and a timestamp and fails if the signature does not verify.

## SmartScreen and antivirus
Even a signed exe can show a SmartScreen warning until it has built up reputation, which takes downloads and time. Compiled AutoHotkey programs are also flagged by some antivirus products by mistake. If that happens, send the file to the vendor as a false positive; for Microsoft Defender use <https://www.microsoft.com/wdsi/filesubmission>.
