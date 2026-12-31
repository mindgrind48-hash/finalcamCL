# finalcamCL

FinalCam, a camera app for iPhone 17 Pro Max, rebuilt from scratch one phase at a time.

**Status:** phase 1 (preview, lenses and zoom, single HEIF photo, private gallery). Not yet confirmed on a phone.

## Install

1. Open the **Actions** tab and pick the newest **Build IPA** run that passed.
2. Under **Artifacts**, download `FinalCam-0.1.0-<run>.ipa`. You need to be signed in to GitHub.
3. Sideload it with SideStore, AltStore or Sideloadly.

Needs iOS 26 or later. Bundle ID: `com.mindgrind.igcam`.

## Build

GitHub Actions uses the `macos-26-intel` runner (Xcode 26). It runs the unit tests, generates the project with XcodeGen, builds without signing and packs the IPA.

If a run is cancelled with "not acquired by Runner", GitHub had no free Mac and nothing was built. Run it again.

## Layout

| Path | Contents |
| --- | --- |
| `App/Sources` | The app |
| `Packages/FinalCamCore` | Logic with no camera or screen code, unit tested |
| `project.yml` | XcodeGen project |
