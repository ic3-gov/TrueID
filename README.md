# TrueID

TrueID v0.1.0 is a native iPhone PDF417 ID barcode reader for staff at age-restricted venues. It runs offline using SwiftUI and AVFoundation, without third-party libraries, accounts or paid APIs.

## What it does

- Uses the rear camera to detect PDF417 barcodes and reads AAMVA driver's license and state ID data.
- Checks encoded date of birth against a configurable minimum age (18 to 25, default 21).
- Checks whether the encoded expiration date has passed.
- Displays green age-eligible, red age-ineligible or expired, and amber manual-review results.
- Includes a flashlight control and optional haptic alerts.
- Keeps the current result in memory only; discards it on the next scan, on opening settings or when the app becomes inactive.
- Saves only the minimum age and haptic preference on the device.

TrueID does not verify the authenticity of an ID, the identity of its presenter, or whether a venue may lawfully admit that person. Compare the physical ID, photo and scan result. Do not treat a green result as proof that the document is genuine.

## Windows setup

Prerequisites: Git for Windows, a GitHub account, and optionally VS Code. No Mac is needed to edit the project or trigger the GitHub build.

1. Open Command Prompt.
2. Clone your existing repository:

   ```cmd
   cd %USERPROFILE%\Documents
   git clone https://github.com/ic3-gov/TrueID.git
   cd TrueID
   ```

3. Extract the source ZIP elsewhere. Copy the **contents** of its `TrueID` folder into the cloned repository, including the hidden `.github` folder and `.gitignore`. Do not replace the repository's `.git` folder. The root should contain `project.yml`, `README.md`, `TrueID`, `TrueIDTests`, and `.github`.
4. Check the changes and push them:

   ```cmd
   git status
   git add .
   git commit -m "Add TrueID v0.1.0"
   git push origin main
   ```

   If your repository uses another default branch, rename it or adjust the workflow branch filter and push command. If Git requests authentication, use Git Credential Manager or a GitHub personal access token rather than your account password.

5. Open the repository's **Actions** tab and select **Build TrueID**. The push to main triggers a build automatically. You can also select **Run workflow**.
6. When the workflow finishes, download the **TrueID-unsigned-iOS** artifact. Extract the downloaded artifact ZIP to obtain `TrueID-unsigned.ipa`.

The workflow uses a hosted macOS runner, XcodeGen, the installed Xcode SDK, an iPhone simulator and XCTest. No paid dependencies are required. GitHub Actions usage is subject to your account's current free allowance, especially for private repositories and macOS runners; check the account billing/Actions settings before enabling repeated builds. Do not enable paid overage if you want zero spending.

## Installing on an iPhone

The artifact is unsigned, so it cannot be installed directly. It must be signed with an Apple-supported provisioning method for the target device. A free personal Apple account can be used for development signing with limited duration, not unrestricted distribution to venues. A compatible Windows sideloading workflow may be able to sign the IPA with a personal account, but this project does not supply or test a signing tool, certificate or provisioning profile. Do not upload Apple credentials to GitHub.

App Store distribution normally requires a paid Apple Developer Program membership. Without paid distribution, treat this as a development prototype rather than a widely deployable business app.

Requirements: iPhone with iOS 17 or later and a compatible rear camera. Camera scanning and haptics must be tested on a physical iPhone. The simulator does not provide equivalent real-camera testing.

## On a Mac (optional)

Install Xcode and XcodeGen, then in the repository root:

```sh
xcodegen generate
open TrueID.xcodeproj
```

Choose a simulator or configure your own development team under Signing & Capabilities for a connected iPhone. The default bundle ID is `gov.ic3.trueid`; change it in project.yml if it conflicts with an existing app ID available to your account.

## Parsing limits

The initial parser handles AAMVA versions 04 through 10 using the standard ANSI header and byte-offset subfile directory. It accepts DL and ID subfiles with a US country marker, valid address region code (DAJ, not necessarily the issuing state), and MMDDYYYY birth and expiry dates. IDs with older, newer, alternate, non-US or malformed formats require manual review. Actual issuer behavior varies; the app intentionally fails closed rather than guessing missing data.

An ID is considered unexpired through its encoded expiration day, based on the device's local calendar. February 29 birthdays are treated as advancing in age on March 1 in non-leap years. Verify that these conventions match your venue policy before real use. The app trusts the device clock; staff must keep it accurate.

The app does not save names, document numbers, addresses, photos, barcode payloads, scan history or analytics. It has no network client. Camera preview and decoded data are processed locally. The host operating system may still expose on-screen information to screenshots or screen recording. Keep the current scan private and avoid capturing real ID data in bug reports.

Before deploying, check local age-verification and ID-scanning requirements and train staff on manual ID inspection. This is a barcode age-check aid, not a counterfeit detection service.

## Tests and device checks

The CI suite uses synthetic fixtures only. It covers birthday boundaries, minimum-age settings, expiration, leap dates, unsupported and conflicting data, malformed directories, ID cards and retained-data minimization.

On a physical test iPhone:

1. Confirm permission denial and retry behavior.
2. Scan a lawfully available test ID under normal and low lighting.
3. Confirm flashlight behavior and haptic preference.
4. Confirm the age threshold changes and results clear on the next scan.
5. Background the app or open settings and confirm the result disappears.
6. Try unsupported data and check that manual review is displayed.
7. Confirm the displayed birth and expiration dates match the test ID.

Never commit actual IDs or barcode dumps to the repository.
