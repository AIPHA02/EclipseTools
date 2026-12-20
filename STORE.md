# Putting ScraggyTools in the Microsoft Store

This is the owner's guide, from no account at all to "submitted". It is for someone who is not a developer.
Do the parts in order. Each part says where the button is and what to type.

What you need before you start:

- A personal Microsoft account (the one you use for Outlook, Xbox or Windows is fine).
- A government ID (passport, ID card or driving licence) and a phone with a camera.
- About one hour for parts 1 to 3, and one more hour for part 5.

Things marked **Not confirmed** are steps that Microsoft's pages don't describe clearly. Read the screen
carefully at those steps.

All Microsoft pages below were read on 2026-12-20.

---

## Part 1. Open a free developer account

Source: <https://learn.microsoft.com/en-us/windows/apps/publish/partner-center/open-a-developer-account>
(updated 2026-10-29) and <https://learn.microsoft.com/en-us/windows/apps/publish/whats-new-individual-developer>.

An individual account is free. Microsoft checks who you are with a photo of your ID and a selfie.

1. Open <https://storedeveloper.microsoft.com> in your browser. Start here, not in Partner Center: Microsoft
   says this is "the only supported entry point" for the free sign-up. Other routes show the old sign-up.
2. Click **Get started for free**.
3. Choose **Individual developer**. Don't choose Company: you can't switch from Individual to Company later,
   and Company needs a registered business.
4. Sign in with your personal Microsoft account, or create one. A work or school account doesn't work for
   Individual accounts.
5. Start the identity check. The page asks you to photograph your ID and take a selfie on your phone. Use the
   real document (not a copy), in good light.
6. You now see your profile, filled in from your ID. Read every field.
7. **The public name (publisher display name).** This is the name shown on the Store page as the maker of
   the app. Microsoft also sends it to the age rating body (IARC).
   - If the profile has a field called **Publisher display name** (or similar) that you can type in, type
     `Yugi`. Microsoft checks that no other account uses the same name, so if `Yugi` is taken, pick another
     short name you are happy to show to everyone.
   - **Not confirmed:** Microsoft's pages say an Individual account publishes "under your own name", and the
     profile is auto-filled from your ID. They don't say whether you may use a nickname instead of your legal
     name. If the only name you can use is your full legal name and you don't want it public, **stop here**
     and don't finish the sign-up. Nothing is lost by stopping.
   - Treat this name as permanent. Microsoft's help pages disagree on whether it can be changed later, and
     changing it later can turn the app into a "different app" for Windows.
8. Finish the setup and click **Go to Partner Center dashboard**.
9. A Microsoft account picker opens. Pick the same account you used in step 4.
10. You land on the **Apps & Games overview** page. If you don't, wait about 5 minutes and refresh, then
    click the **Apps & Games** tile. Or open <https://aka.ms/submitwindowsapp>.
11. Write down the public name you chose. Part 3 needs it.

---

## Part 2. Reserve the app's name

Source: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/reserve-your-apps-name>
(updated 2026-08-24). Rules: Microsoft Store Policies 10.1.1 and 11.2,
<https://learn.microsoft.com/en-us/windows/apps/publish/store-policies> (version 7.20).

Rules for the name:

- No Pokémon names in it (this rules out "Scraggy" and "ScraggyTools"), and no "PokeMMO". Those are other
  people's trademarks. Microsoft says a trademarked name can get the app removed.
- No emoji or unusual symbols. No version numbers or dates at the end.
- Short is better: long names get cut off.
- The name chosen is **EclipseTools**. If it is taken, pick another one and tell your helper.

Steps:

1. Open <https://aka.ms/submitwindowsapp> (Partner Center, Apps and games).
2. Click **New product** (near the top of the page).
3. Click **MSIX or PWA app**. Don't choose **Game**.
4. Type the name and click **Check availability**. A green check mark means it is free.
5. Click **Reserve product name**.
6. A reservation lasts 3 months. If nothing is submitted in that time, Microsoft drops it. You may reserve
   more than one name and choose later.
7. After reserving, Partner Center opens the app's overview page. Keep this tab open.

Before you build the package (part 4): the app name inside the package must be one of your reserved names,
spelled exactly the same. Otherwise the upload fails with "The name found in the package is not one of your
reserved app names" (source: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/resolve-submission-errors>).
The package takes the name from a fourth GitHub variable, `STORE_DISPLAY_NAME` (part 3).

---

## Part 3. Copy the app's identity into GitHub

Sources: <https://learn.microsoft.com/en-us/windows/apps/publish/view-app-identity-details> (updated 2025-12-18),
<https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/app-package-requirements>
(updated 2026-08-24), and GitHub's
<https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-variables>.

Microsoft gives your app three values, and you reserved its name. The package must contain all four exactly, or the upload is refused.
These values are not secret: anyone who installs the app can see them.

**Find them in Partner Center:**

1. On the app's overview page, look at the menu on the left.
2. Click **Product management** to open it, then click **Product identity**.
3. You see a list. You need these three lines:
   - **Package/Identity/Name** (looks like `12345Yugi.EclipseTools`)
   - **Package/Identity/Publisher** (looks like `CN=` followed by letters and numbers)
   - **Package/Properties/PublisherDisplayName** (your public name from part 1)
4. Copy each one with the copy button or by selecting the text. Microsoft says the values are
   case-sensitive and every space and dot must match. Don't type them by hand.

**Put them in GitHub:**

1. Open <https://github.com/AIPHA02/ScraggyTools> and sign in.
2. Click **Settings** (the tab with the gear icon, at the top right of the tab row, after **Insights**).
   If you don't see it, click the **...** menu at the end of the tab row.
3. In the left sidebar, click **Secrets and variables**, then **Actions**.
4. Click the **Variables** tab (next to **Secrets**). Use Variables, not Secrets.
5. Click **New repository variable**.
6. In **Name** type `STORE_IDENTITY_NAME`. In **Value** paste the Package/Identity/Name value.
   Click **Add variable**.
7. Click **New repository variable** again. Name `STORE_PUBLISHER`, value the Package/Identity/Publisher
   value (including `CN=`). Click **Add variable**.
8. Click **New repository variable** again. Name `STORE_PUBLISHER_DISPLAY_NAME`, value the
   Package/Properties/PublisherDisplayName value. Click **Add variable**.
9. Click **New repository variable** again. Name `STORE_DISPLAY_NAME`, value the reserved name exactly
   (`EclipseTools`). Click **Add variable**.
10. Check that the list now shows all four names, spelled exactly as above.

---

## Part 4. Get the .msix file from GitHub

Sources: the repo's `.github/workflows/release.yml` (workflow "Build exe"), and
<https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/app-package-requirements>
for the version rule.

The .msix is the file you upload to the Store. GitHub builds it for you. It is attached to the build run as a
download called **ScraggyTools-Store**. It is not attached to the public release.

Use a build made from a release tag. The Store needs a real version number like `3.2.0.0`, and Microsoft
says the first number can't be 0. **Not confirmed:** a manual run (without a tag) may give the package a
placeholder version that starts with 0, which the Store would refuse.

Do part 3 first. A build made before the four variables existed has the test identity and is refused.

1. Make a release on GitHub as you always do (tag like `v3.2.0`). This starts the "Build exe" workflow.
   (Only for a test of the steps: **Actions** tab, click **Build exe** in the left list, then the
   **Run workflow** button on the right, then the green **Run workflow** button.)
2. Click the **Actions** tab at the top of the repo.
3. Click the newest run of **Build exe** (it shows your tag name). Wait for the green check mark.
4. On the run's **Summary** page, scroll down to the **Artifacts** section at the bottom.
5. Click **ScraggyTools-Store**. Your browser downloads a .zip file.
6. Right-click the .zip, choose **Extract All**, then **Extract**.
7. Inside is the .msix file. Keep it somewhere you can find it.
8. Download it soon: GitHub deletes run downloads after a set number of days (the exe download is kept
   30 days).

---

## Part 5. Fill in the submission

Source for the whole part: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/create-app-submission>
(updated 2026-08-24). Each section below has its own source too.

1. Open <https://aka.ms/submitwindowsapp> and click your app.
2. In the **Product release** section, click **Start submission** (for later updates it says
   **Start update**). A draft opens with a list of sections.
3. Fill in the sections below in any order. Click **Save** at the bottom of each section before you leave it.

### 5a. Pricing and availability

Source: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/price-and-availability>
(updated 2026-12-16).

1. **Markets:** leave it as it is (all markets). That is the default.
2. **Visibility / Discoverability:** leave **Make this product available and discoverable in the Store**.
3. **Audience:** leave **Public audience**.
4. **Schedule:** leave it as it is ("as soon as possible").
5. **Pricing / Base price:** open the drop-down and choose **Free**.
6. **Free trial:** leave **No free trial**.
7. Click **Save**.

### 5b. Properties

Sources: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/enter-app-properties>
(updated 2026-12-03), <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/support-info>
(updated 2026-04-21), <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/categories-and-subcategories>.

1. **Category:** choose **Utilities + tools**. Leave subcategory and secondary category empty.
   Why not **Games**: once an app is in Games, it can never leave it. ScraggyTools doesn't run or control the
   game; it is a timer and overlay helper. (This is our judgment, not a Microsoft ruling.)
2. **Privacy policy:** the page asks whether the app accesses, collects or transmits personal information.
   ScraggyTools doesn't (see `PRIVACY.md`). Answer **No**, and still paste the URL:
   `https://github.com/AIPHA02/ScraggyTools/blob/main/PRIVACY.md`.
   This link only works once the Store work is merged into `main` on GitHub. Open it in your browser
   first; if it shows "404", ask your helper to merge before you submit.
   If Partner Center has already set the answer to **Yes** (it does this when it sees certain package
   capabilities), keep it and paste the same URL.
3. **Website:** `https://github.com/AIPHA02/ScraggyTools`
4. **Support contact info:** `https://github.com/AIPHA02/ScraggyTools/issues`. Don't use a personal email.
5. **Phone number and address:** optional for individual accounts. Leave it empty.
6. **Display mode, Product declarations, System requirements:** leave them unchecked. In particular, don't
   tick the accessibility box: Microsoft lists that as a common reason to fail.
7. Click **Save**.

### 5c. Age ratings

Source: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/age-ratings>
(updated 2026-08-23).

The rating comes from a multiple-choice questionnaire run by IARC. You must answer truthfully.

1. Open **Age ratings**.
2. The answers are prepared in the repo, in `store/listing/age-rating.md`.
   Use that file. Don't guess: if a question on screen isn't covered in the file, click the small info icon
   next to the question and answer for what the app really does.
3. The first question asks for the category that best describes the app. Then more questions follow.
4. Click **Save and generate**. You see the ratings. Click **Edit** if you need to fix an answer.
5. IARC emails you a rating certificate after the app is published.

### 5d. Packages

Source: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/upload-app-packages>
(updated 2026-12-03).

1. Open **Packages**.
2. Drag the .msix from part 4 into the upload box, or click the box and pick the file.
3. Wait until it shows **Validated**. If you see an error in red:
   - "The name found in the package is not one of your reserved app names": see the end of part 2.
   - An error about the publisher or identity: one of the four GitHub variables in part 3 doesn't match.
     Fix the variable, build again (part 4), remove the old package with **Remove**, upload the new one.
4. **Device family availability:** only **Windows 10/11 Desktop** is ticked. That is correct. Keep the box
   that lets Microsoft offer the app to future device families ticked.
5. The package doesn't need your own signature. Microsoft signs it after it passes certification (source:
   <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/app-package-requirements>).
6. Click **Save**. The section can stay "Incomplete" until every other required section is done.

### 5e. Store listings

Sources: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/add-and-edit-store-listing-info>
(updated 2026-12-18), <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/screenshots-and-images>
(updated 2026-08-24).

1. After the package upload, the overview page shows the language **English (United States)** under
   Store listings. Click it. (If no language is shown, click **Add/remove languages** on the overview page.)
2. Open `store/listing/en-us.md` in the repo. Paste each part into the field with the same name:
   - **Product name:** choose your reserved name from the drop-down.
   - **Description** (required, plain text, no links).
   - **What's new in this version:** Microsoft says to leave it empty for the first submission, even
     though the file has text for it. Use that text for the first update.
   - **Product features**, **Short description**, **Keywords** (search terms, at most 7), **Copyright and
     trademark info**, **Additional license terms**, **Developed by**: paste if the file has them.
   - The file's support and privacy links belong in **Properties** (5b), not here.
3. **Screenshots** (at least 1 required, up to 10): use the PNG files in `store/screenshots/`. Microsoft
   wants PNG, 1366 x 768 or larger. Drag them in, then drag to put the best one first. You can type a short
   caption under each (200 characters at most).
4. **Store logos:** optional. Skip unless the listing file says otherwise. The Store uses the logo from the
   package.
5. Click **Save**.

### 5f. Submission options

Sources: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/manage-submission-options>
(updated 2026-08-17), <https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/app-capability-declarations>
(updated 2026-12-03).

1. **Publishing hold options:** choose **Don't publish this submission until I select Publish now** if you
   want to look at the Store page before it goes live. Otherwise leave the default (publish as soon as it
   passes).
2. **Notes for certification:** a real person reads this. Paste:

   > ScraggyTools is a small tray program with a grid overlay, two timers and music buttons. No account or
   > sign-in is needed. After start it shows a launcher window; the tray icon (bottom right) reopens it.
   > The grid shows with F9. The timers play a sound when they end. It never reads or controls any game;
   > the only keys it sends are the standard media keys (play/pause, next, previous) when the user clicks
   > its music buttons. Its only network use is asking public time servers for the current time.
   > Date of these notes: (type today's date).

3. **Restricted capabilities:** a box asks why the app needs **runFullTrust**. Paste:

   > ScraggyTools is a classic Win32 desktop program (built with AutoHotkey v2) packaged as MSIX. A Win32
   > exe can only run from an MSIX package as a full-trust app, so the package must declare runFullTrust.
   > The app uses normal desktop features: a tray icon, global hotkeys that the user chooses, a
   > click-through always-on-top grid window, timer sounds, the media play/pause/next keys, and per-app
   > volume through the Windows audio API. It installs no driver or service, writes only to its own
   > package storage (settings, and its unpacked sounds and picture), and collects no personal data.

   Microsoft says approval of a restricted capability can add time to certification, and is usually not
   asked again for updates.
4. **Submission notification audience:** leave it. You, as the account owner, always get the emails.
5. Click **Save**.

### 5g. Submit

1. Go back to the app's overview page. Every section should say **Complete**.
2. Click **Submit for certification** (some pages call it **Submit to the Store**).

You are done with your part. The rest happens at Microsoft.

---

## Part 6. After you submit

Sources: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/app-certification-process>
(updated 2026-08-24), <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/publish-update-to-your-app-on-store>
(updated 2026-08-24), <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/app-package-requirements>.

**How long it takes**

- Certification "can take up to three business days". The runFullTrust check can add some time.
- After it passes, the Store page usually appears within about 15 minutes. The status on the overview page
  changes to **In the Store**, and you get an email.
- If you chose the publishing hold in 5f, click **Publish now** on the certification status page when you
  are ready.
- To get the Store link: **Product management** > **Product identity**. The link looks like
  `https://apps.microsoft.com/detail/` followed by the Store ID.

**If it fails**

1. You get an email, and the submission's status page shows a **certification report**.
2. The report says which test failed or which Store policy (a number like 10.1.1) wasn't met. Look the
   number up in <https://learn.microsoft.com/en-us/windows/apps/publish/store-policies>.
3. Fix the problem. For a listing problem (text, screenshot, category), change it in Partner Center. For a
   problem in the program or the package, ask your helper to fix it, then make a new release (part 4).
4. Start a new submission (part 5, step 2) and submit again.
5. Questions about a result: reply to the certification email, or open a support ticket at
   <https://aka.ms/windowsdevelopersupport>.

**Updates**

1. Make a new release on GitHub with a higher version tag, for example `v3.2.1` after `v3.2.0`.
   The Store always gives people the highest version, so the number must go up every time. Never reuse a tag.
2. Download the new **ScraggyTools-Store** file from that run (part 4).
3. Open the app in Partner Center and click **Start update** in the **Product release** section. This copies
   your last submission.
4. In **Packages**, remove the old .msix and upload the new one. If Partner Center offers to remove
   "redundant packages", accept.
5. In **Store listings**, fill in **What's new in this version** (1500 characters at most). Change other
   sections only if something changed.
6. Click **Submit for certification**. People who have the app get the update automatically.
7. You can change only the listing (text, screenshots) without a new package: start an update, edit,
   submit.
