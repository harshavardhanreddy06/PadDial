# PadDial

![PadDial app icon](Resources/PadDialIcon.png)

**Your trackpad, now a dial.** A native, local-only menu bar utility for Apple Silicon MacBooks. Use single-finger swipes along the four trackpad edges to adjust sound, brightness, media, and more. All eight directions are independently configurable.

> **Development preview (1.0.0):** This project targets Apple Silicon (arm64) and macOS 13+. Its source and packaging assets were prepared in a Linux environment, not compiled on a Mac. GitHub Actions is the first native compile/test step. Trackpad and display behavior must be verified on a physical MacBook before treating this build as production-ready.

## Default gestures

| Edge | Swipe | Action |
|---|---|---|
| Left | Up | Increase built-in screen brightness |
| Left | Down | Decrease built-in screen brightness |
| Right | Up | Increase default output volume |
| Right | Down | Decrease default output volume |
| Top | Left / Right | Previous / next desktop (Control + arrow) |
| Bottom | Left / Right | Previous / next media track |

Select an edge in the menu bar popover, then choose an action for each arrow. You can choose volume up/down, brightness up/down, mute, media, Mission Control, desktop switching, keyboard backlight, minimize, full screen, a custom keyboard shortcut, or Disabled. For custom shortcuts, use e.g. `cmd+shift+k`, `ctrl+left` or `option+space`. The key codes use physical ANSI positions; non-US layouts may differ. Shortcut actions are sent once per continuous gesture; volume and brightness repeat with distance.

## Build a DMG using GitHub Actions (recommended)

You do not need to install Xcode locally for this route.

1. Create a new repository in GitHub (e.g. `PadDial`). Keep it empty initially. A private repository is fine, subject to GitHub's Actions usage limits.
2. Extract the project ZIP. The folder named `PadDial` is the repository root. Make sure hidden files such as `.github/workflows/build-dmg.yml` and `.gitignore` are included.
3. From Terminal, in that folder:

   ```bash
   git init -b main
   git add .
   git commit -m "Initial PadDial macOS app"
   git remote add origin https://github.com/YOUR_USERNAME/PadDial.git
   git push -u origin main
   ```

   Replace YOUR_USERNAME and the repository name as needed. Alternatively use GitHub Desktop and publish the repository.

4. Open the GitHub repository → **Actions** → **Build PadDial DMG**. The first push starts a build automatically. Alternatively choose **Run workflow**, select main, and run it manually.
5. After a green run, open the run summary and download **PadDial-macOS-arm64** under **Artifacts**. GitHub wraps the artifact in a ZIP. Extract it to get `PadDial-1.0.0-arm64.dmg` and its SHA-256 checksum.
6. Open the DMG and drag PadDial into Applications. Eject the DMG, then launch the installed application. See the signing and permissions notes below.

The workflow uses the hosted **macos-15** arm64 runner. It compiles Swift, runs the pure gesture-engine unit tests, builds the release binary, checks the binary is arm64, constructs the .app, builds the original icon, applies an ad-hoc signature, verifies the app signature, creates a compressed DMG with an Applications symlink, verifies the image, and creates a SHA-256 checksum.

### Optional GitHub Release

To publish a downloadable DMG in the repository's Releases tab, make sure VERSION is set to the desired version, commit changes, and push a matching tag:

```bash
git tag v1.0.0
git push origin v1.0.0
```

The tag workflow checks VERSION, builds and tests the app, then publishes or updates the release with the DMG and checksum. No Apple signing secrets are required for the unsigned-development distribution path. If GitHub repository/organization policies block release write permissions, use the Actions artifact instead or adjust the policy as appropriate.

## Local build

Use an Apple Silicon Mac, macOS 13 or newer, Xcode 15+ or compatible command line tools. The recommended CI uses macOS 15. Install Xcode command line tools if necessary with `xcode-select --install`.

```bash
swift test --arch arm64
bash scripts/build-dmg.sh
open dist/PadDial-1.0.0-arm64.dmg
```

Open Package.swift in Xcode to edit and debug the source. For installation, use the packaged .app so the app has a stable bundle identifier, icon, and LSUIElement (menu bar only) setting. The package has no third-party dependencies. The icon PNG and all standard iconset assets are included, so Pillow is **not** needed to build. Run `python3 scripts/create-icon.py` with Pillow only if you want to regenerate the icon.

## First launch

- Install by dragging the app to Applications before launching; don't launch from inside the DMG.
- Locate the small trackpad symbol in the macOS menu bar. This app does not have a permanent Dock icon.
- The status initially shows "Waiting for trackpad touch". Touch the trackpad; a delivered frame changes it to "Trackpad connected".
- Try the two built-in controls first: swipe up/down at the right or left edge away from corners. Use the **Test** play button beside each action to separate action failures from touch-detection failures.
- Accessibility is needed for synthetic keyboard and media events. Use **Allow…** in settings or open System Settings → Privacy & Security → Accessibility, add PadDial from Applications and enable it. Refresh status or relaunch if needed. Direct Core Audio volume and DisplayServices brightness do not require synthetic key events.
- If macOS asks for Input Monitoring permission for trackpad access, review the prompt and approve the installed application only if you trust it. No sudo or disabling system security is needed.
- If an ad-hoc development build is blocked by Gatekeeper, review the warning and, if you trust the build, use macOS's normal per-app approval in Privacy & Security. Do not disable Gatekeeper system-wide. If the system offers no approval path, build and run locally or properly sign and notarize the application.
- Tune edge width and sensitivity, or turn on **Require Option key** to avoid accidental activation.
- Use "Launch at login" after installation if desired. Approve the Login Item if macOS asks.

## What is implemented

- Background accessory application with AppKit status item and SwiftUI popover.
- All four edges, eight directional mappings, default actions and custom keyboard shortcuts.
- Proportional volume and built-in brightness steps, media/desktop/keyboard actions, and optional HUD.
- Edge-only start, corner rejection, single contact recognition, finger-change rejection, motion axis guard, click/drag rejection, jitter threshold and optional modifier.
- Persisted preferences with UserDefaults and macOS 13+ ServiceManagement login item.
- Original app icon and monochrome menu bar icon.
- Explicit action preview, trackpad connection status, pause/resume, reconnect, reverse vertical coordinates, reset and quit.
- Pure Swift gesture core, XCTest suite, shell packaging script, GitHub Actions artifact/release workflow.

## Manual hardware acceptance test

A hosted macOS runner has no physical trackpad. A green GitHub build does not prove hardware support.

1. Confirm the app icon appears in Finder and the menu bar symbol appears without a Dock icon.
2. Verify an ordinary central swipe does not change settings. Place one finger near each edge and swipe both directions; confirm the default actions.
3. Test a corner start, two-finger scroll, starting in the center then sliding to the edge, and clicking/dragging; none should trigger an edge action.
4. Change individual directions to Disabled, custom shortcuts, or media controls and verify new behavior. Test the keyboard and desktop system shortcuts separately in System Settings if needed.
5. Check volume and brightness limits, rapid reversal, the HUD, sensitivity and edge width. If vertical movement is reversed, use the reverse-direction toggle.
6. Pause, resume, quit and relaunch; validate that mappings persist and paused gestures do nothing.
7. Sleep/wake and use reconnect; if the default device stays unavailable, quit and relaunch. Verify launch-at-login on the installed app.
8. Test with any other audio output device and on your exact macOS version before sharing.

## Compatibility and technical limitations

PadDial is an experimental native utility, not an App Store-ready release. Apple's public APIs do not expose the global per-finger trackpad coordinates needed here. The isolated C bridge dynamically loads private MultitouchSupport and DisplayServices at runtime and verifies symbol availability. Their ABI and device behavior can change across Mac models and OS releases. The listener uses the default multitouch device, not a list of selectable devices; an external Magic Trackpad or other input configuration may not be detected as intended. Current support is unverified on specific models.

The default listener reads only one contact and never stores, logs or sends raw touch coordinates. A paused listener drops frames before reading their contents; the framework registration remains process-local until quit to avoid undocumented stop/unregister races. Reconnect rechecks the running state when supported. The app observes touches rather than intercepting macOS's event stream, so the cursor can still move during a one-finger edge swipe. The built-in macOS scrolling and gestures still operate; use the Option-only mode to reduce interference.

Internal-screen brightness uses private DisplayServices with a minimum value for safety; third-party external displays/DDC are not implemented. Core Audio volume adjusts the default output when supported; fixed-volume/HDMI devices may not accept changes. Synthetic media and backlight keys are best-effort and depend on macOS and the current hardware. The system may ignore a sent action, e.g. if shortcuts are disabled or no media app is playing. Custom keyboard shortcuts are posted to the frontmost application. Test buttons deliberately invoke the system action, not a simulation.

The workflow creates an **ad-hoc signed, not notarized** .app inside a DMG. Ad-hoc signing is not a Developer ID signature. No notarization credentials are included. For public distribution, obtain Developer ID signing credentials and implement official signing, notarization and stapling; private API use can still affect compatibility or distribution eligibility. App Store distribution is not planned.

## Project layout

```text
PadDial/
  .github/workflows/build-dmg.yml
  Package.swift
  VERSION
  Sources/
    PadDialCore/Gestures.swift
    TrackpadBridge/
      include/TrackpadBridge.h
      TrackpadBridge.c
    PadDial/
      main.swift
      AppModel.swift
      SettingsView.swift
      GestureHUD.swift
      SystemActions.swift
  Tests/PadDialCoreTests/GestureTests.swift
  Resources/
    Info.plist
    PadDialIcon.png
    AppIcon.iconset/
  scripts/
    build-dmg.sh
    create-icon.py
```

## Reference links

- GitHub hosted runners: https://docs.github.com/en/actions/reference/runners/github-hosted-runners
- Apple's ServiceManagement: https://developer.apple.com/documentation/servicemanagement/smappservice
- Code signing and notarization: https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution
- Private framework ABI reference (community documentation; not guaranteed by Apple): https://github.com/calftrail/TrackMagic/blob/master/MultitouchSupport.h

No external code libraries or artwork are bundled; the app icon is generated by the included script.
