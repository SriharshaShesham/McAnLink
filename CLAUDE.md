# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

McAnLink is an Android ↔ macOS companion app modelled on Microsoft's Link to Windows and Apple's
iPhone–Mac Continuity. `docs/roadmap.md` is the authoritative feature status (tested end to end, built
but hardware-unverified, not built with a reason). `docs/protocol.md` is the wire protocol. The
research that justifies the design is in `reports/` (Phone Link parity; Apple Continuity). Check a
feature's tier there before promising it.

- `android/`: Kotlin + Jetpack Compose. minSdk 29, compileSdk/targetSdk 35. Flavors `play` (no
  SMS/call/battery-exemption/install permissions, no updater) and `direct` (everything; checks GitHub
  releases). Flavor-only permissions live in `src/direct/AndroidManifest.xml`.
- `mac/`: Swift package (Swift 6 language mode), SwiftUI + AppKit, Network.framework, CryptoKit,
  VideoToolbox/AVFoundation, CoreBluetooth, UserNotifications. macOS 14+. No Xcode project.
- `proto/mcanlink.proto`: documents message shapes; the wire is JSON inside TLS on purpose.

## Commands

Android:

```sh
cd android
./gradlew :app:assembleDirectDebug :app:assemblePlayDebug
./gradlew :app:testDirectDebugUnitTest
./gradlew :app:testDirectDebugUnitTest --tests "dev.mcanlink.app.pairing.PairingCodeTest"
```

Mac (owner has Command Line Tools only, no Xcode):

```sh
cd mac
swift build
Scripts/test.sh                              # Swift Testing; plain `swift test` silently runs nothing here
Scripts/test.sh --filter sharedVector        # one test
Scripts/bundle.sh release                    # McAnLink.app (ad-hoc signed); copy to /Applications
MCANLINK_RENDER=<dir> Scripts/test.sh --filter RenderTests   # render screens to PNG for a visual check
```

End to end against the emulator (`Medium_Phone_API_36.0`) or a phone:

```sh
adb forward tcp:47124 tcp:47123
MCANLINK_E2E=1 Scripts/test.sh --filter linkPairAndExercise          # pairs; confirm on the phone
MCANLINK_E2E=1 MCANLINK_PHONE_ID=<id> Scripts/test.sh --filter EndToEnd
```

Test output is fully buffered until the run ends, so drive the phone side by watching its UI
(`adb shell uiautomator dump`) rather than the log. Inject events with `adb emu sms send`,
`adb emu gsm call`, `adb shell cmd notification post`. Background apps can't open activities, so
screen-share consent and pairing arrive as notifications when the app isn't in front.

Write Mac tests with `import Testing`, not XCTest. Network.framework handlers are `@Sendable`;
classes that own a private serial queue are `@unchecked Sendable` with the invariant documented.

## Architecture

### Link and trust (read `docs/protocol.md`)

- The phone is the TLS server (`net/ControlServer.kt`, fixed port 47123, Bonjour `_mcanlink._tcp`)
  with its Keystore P-256 key and auto-generated self-signed cert (`net/DeviceIdentity.kt`).
  `deviceId = base64url(SHA-256(SPKI))[0:22]`.
- The Mac is the client (`PhoneLink.swift`). Its TLS verify block pins the phone by device id. It
  **must be installed before `NWParameters` is handed to `NWConnection`**, which copies the options:
  that ordering bug once produced `-9808 bad certificate format`.
- Handshake: hello, `auth_challenge`, the Mac's ECDSA signature, optional SAS pairing (`PairingCode`
  on both sides, shared vector `222261`), then `auth_ok`. Nothing reaches `features/Router.kt`
  before authentication. Never trust a self-asserted id (KDE Connect CVE-2025-66270).
- The phone drops sessions silent for 60 s; the Mac pings every 10 s.
- A second TLS connection with `channel: "screen"` carries binary H.264 packets; see
  `features/Screen.kt` and `ScreenView.swift` (`H264Renderer` → `AVSampleBufferDisplayLayer`).
- With a phone on adb, the Mac prefers `ScrcpyStream.swift` (scrcpy's server, no share prompt) and
  feeds the same renderer. The server jar deletes itself on start, so it is pushed every time;
  its wire format is documented at the top of that file. Test: `MCANLINK_SCRCPY_TEST=1
  Scripts/test.sh --filter appOnItsOwnDisplay`.

### Android

- `service/CompanionService.kt` is a `connectedDevice` foreground service that adds the
  `mediaProjection` type only while sharing the screen. It owns the server, discovery, the
  status/SMS/call watchers, Bluetooth presence and the background update check.
- `features/Router.kt` dispatches messages. Every handler checks its `Feature` switch from
  `settings/SettingsStore.kt`. Call `settingsChanged(context)` after a switch changes; it refreshes
  watchers and re-sends capabilities. Features live one area per file under `features/`.
- Broadcasts go through `LinkState.outbound`, which drops on overflow. Files are written to each
  session directly so chunks are never lost.
- Activities that need the person (pairing, screen consent, insert, unlock) are reached by a
  heads-up notification, plus a direct start when the app is in front.
- `service/StartLinkReceiver.kt` is exported but guarded by DUMP, so only the adb shell can
  start the link (the Mac's "Turn it on" when the link was switched off on the phone).
- `update/UpdateChecker.kt`: GitHub `releases/latest` → "Update available" → DownloadManager → the
  system installer. Direct flavor only. A private repo returns 404 to the app.

### Mac

- `McAnLinkApp.swift`: `AppDelegate` owns `AppModel` and creates every window with AppKit
  (main, Settings, pairing). It is a regular app (Dock icon,
  window on launch, `--background` starts quietly) plus a MenuBarExtra. SwiftUI `openWindow` from a MenuBarExtra in an LSUIElement app doesn't
  work, so don't reintroduce it.
- `AppModel.swift` handles every message and holds all state. `Features.swift` has
  `TransferManager` (files in ~/Downloads/McAnLink), `PowerMode` (adb/scrcpy) and `UnlockService`.
  `MacServices.swift` has Notification Center, browser tab via AppleScript, hotspot via
  `networksetup`, Focus via `shortcuts`, `PresenceMonitor` and `ScreenLock`.
- `SetupGuide.swift` is the first-launch setup window (Auto Blocker, APK, USB debugging, link,
  wireless setup); it opens once when no phone is linked, and from Phone › Setup Guide. Keep its
  steps in step with the README's Setup section.
- `Views.swift` holds all screens. Everything in the menu bar panel is also in the main window
  (Home pane, Settings in the sidebar, Go and Phone menus in `McAnLinkApp.swift`); keep them in step.
  `AppDelegate.shared` is set in `init`: `NSApp.delegate` is SwiftUI's proxy, not our class.
  Discovery must browse `.bonjourWithTXTRecord` or the phone's TXT `id` never arrives.
- `HomeViews.swift` (dashboard, setup and permissions cards), `SettingsViews.swift` (card settings),
  `ContactsPane.swift` and `PhoneSetup.swift` (contacts, permissions, wireless debugging, camera).
  `Theme.swift` tokens switch between light and dark via `NSColor(name:dynamicProvider:)`; use
  `Peacock.*` and `PFont.*`, never literal colors or `.font(.caption)`. Text on `Peacock.hero` uses
  `Peacock.onHero` (the hero stays dark in both themes).
- `Views.swift` layout: The sidebar uses custom `SidebarRow`s, not `List` selection,
  so the highlight follows the palette instead of the system blue.

## Design

All UI is rich, dark and peacock-themed: the owner's global rule asks for blue-and-orange or
peacock-feather touches and a grand presentation. Use the tokens in
`android/.../ui/Theme.kt` + `ui/Components.kt` and `mac/Sources/McAnLink/Theme.swift`:
- An orange gradient with dark text is the only primary-action style.
- Teal and blue are for surfaces and selection.
- Gold hairlines and the feather-eye motif are for ornament.
- Headings use a serif display face.

The design canvas is https://claude.ai/artifact/K3UMii1EevpZj9P15Do2SM, which includes a
"Phone settings" row.

## Releases

Releases go to `SriharshaShesham/McAnLink`, which both
in-app updaters check without signing in, so they see releases only while that repo is public (the phone's `UPDATE_REPO`, the Mac's `Updater.repo`). Build number = 1000 + commit
count (Android `versionCode`, Mac `CFBundleVersion`); release notes end with `Build: N` and the updaters
compare that. Commit first, then:

- Stable: bump `mcanlinkVersion` in `android/app/build.gradle.kts` and `CFBundleShortVersionString` in
  `mac/Info.plist`, then `mac/Scripts/publish.sh stable notes.md` (tag `vX.Y.Z`).
  It also bumps the Homebrew cask `Casks/mcanlink.rb` in `SriharshaShesham/homebrew-tap`
  (`brew install --cask SriharshaShesham/tap/mcanlink`).
- Nightly: `mac/Scripts/publish.sh nightly` (pre-release `nightly-<build>`), offered only to people who turn
  on Nightly builds.

APKs are debug-signed with this Mac's `~/.android/debug.keystore`; builds from elsewhere won't install over
them. Asset names must contain "android" and end in `.apk`, and "macOS.zip" for the Mac. Keep release notes
free of references to Claude.
