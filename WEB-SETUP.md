# TrueID Web v0.2.0

This update adds a Progressive Web App to the existing TrueID GitHub repository. It keeps the native SwiftUI source and existing iOS build workflow unchanged.

The app runs on HTTPS and uses a locally bundled free, open-source ZXing PDF417 decoder. There are no paid APIs, account requirements, advertisements or external barcode scanning services. It supports a rear camera, local image decoding, offline operation after the first successful online visit, and a configurable age threshold.

## Publish with GitHub Pages

1. Open the existing local TrueID repository in Windows File Explorer.
2. Extract this ZIP directly into that repository. The ZIP adds the following files and folders (do not delete or replace the existing native source):
   - `web/`
   - `.github/workflows/pages.yml`
   - `WEB-SETUP.md`
3. On GitHub, open the repository's Settings, then Pages. GitHub Pages on a free account requires a public repository. Make it public only if you are comfortable publishing its source and have checked that it contains no private information.
4. Set **Build and deployment > Source** to **GitHub Actions**. You do not need to select or install one of the suggested workflows.
5. In Command Prompt, within the repository, run:

   ```cmd
   git add .
   git commit -m "Add TrueID progressive web app"
   git push origin main
   ```

6. Open GitHub's Actions tab and select **Deploy TrueID Web**. It starts automatically on a push to main or manually via Run workflow. The existing macOS workflow may also run, but the web version does not require that workflow. You can disable the old workflow from its Actions menu if you no longer need native builds.
7. When the deployment succeeds, use the URL displayed by GitHub Pages under Settings > Pages. For a standard project site with no custom domain, the expected URL is https://ic3-gov.github.io/TrueID/.

## Install on your iPhone

1. Open that HTTPS URL in Safari.
2. Wait until the app says **Offline access ready**.
3. Tap Share, then **Add to Home Screen**.
4. If your iOS version offers the **Open as Web App** toggle, enable it. Tap Add.
5. Launch TrueID from the Home Screen. Allow camera permission when prompted. Open it once while connected so the installed web app can cache its own offline files.

There is no IPA or Apple developer signing required. The app can be removed by deleting its Home Screen icon. Safari and iOS can remove cached storage, so offline availability is not guaranteed indefinitely; reconnect if necessary.

## Local development on Windows

Install Node.js 22 or later and open Command Prompt in the repository:

```cmd
cd web
npm ci
npm test
npm run build
```

Serve the compiled `web/dist` directory using a local static server. For example, with Python installed:

```cmd
cd dist
python -m http.server 8080
```

Use http://localhost:8080 on your PC. A plain HTTP URL on another device is not a secure camera context, so test the iPhone on the HTTPS Pages deployment instead.

## Privacy and behavior

The app processes live camera frames in a local Web Worker. It can also decode an image selected on the device. No photos or decoded data are transmitted, written to local storage or included in crash/analytics logs. Only the threshold and vibration preference are saved. The browser may retain a photo that was taken or selected independently of this app.

The installed PWA caches static app resources and its bundled decoder, not ID scans or camera frames. Results clear after 60 seconds, when the scanner is reset, when settings open, or when the app is backgrounded. The app has no scan history. The page may still be visible in OS screenshots or screen recording.

Camera permission, autofocus, torch access and vibration capability depend on the browser and phone. Safari may not expose torch control or vibrations; those features are optional and the flashlight button appears only if the active camera advertises torch support. If live scanning is unreliable, select a sharp image of an authorized test barcode.

The parser deliberately accepts only supported US ANSI AAMVA versions 04–10 with valid directory entries, country marker, address region and date fields. Older, newer, foreign, damaged or unusual barcodes require manual review. The address region (DAJ) is not necessarily the issuing state. The app accepts expiration through the encoded expiration day and treats February 29 birthdays as advancing on March 1 in non-leap years. It uses the device clock. Review these policies for the venue before deployment.

A passing scan only means the encoded birth date and expiration date pass the app's checks. It does not prove the document is genuine, that the presenter is its owner, or that admission is lawful. Compare the scan with the physical ID and presenter, and verify local ID-scanning requirements before deployment.

## Tests

Run `npm test` for parser and age checks plus generated synthetic PDF417 decoder tests. The image tests use ordinary fictional strings rather than real ID data. GitHub Actions runs these tests before deploying the web app. Test camera, offline behavior and the Home Screen installation on a physical iPhone before using TrueID at a venue.

## Third-party software

ZXing JS library (Apache-2.0): https://github.com/zxing-js/library

The build copies applicable dependency license files into the deployed static site. Other development dependencies are listed in package.json and are not loaded at runtime.
