# McAnLink roadmap and status

Phases follow the two research reports in `reports/`. Status as of
**v0.2.0 (2026-11-29)**:

- ✅ **Built and tested end to end.** Real Mac code talking to the Android
  emulator over an adb port forward, via `mac/Tests/McAnLinkTests/EndToEndTests.swift`.
- 🟡 **Built, not yet proven on real hardware.** Needs a physical phone and
  Mac: Bluetooth, biometrics, the lock screen, a camera.
- ⛔ **Not built.** The reason is given on each line.

## Phase 0 · Foundation

- ✅ TLS 1.3 link. The phone presents its Android Keystore certificate and the
  Mac pins it by device id.
- ✅ The Mac proves its identity by signing a challenge
  (`mcanlink-auth-v1 ‖ nonce ‖ phoneKey ‖ macKey`).
- ✅ Nothing is parsed before authentication.
- ✅ First-time pairing shows matching 6-digit codes on both screens, and both
  people confirm. Tested: the phone and the Mac both showed 04 42 26.
- ✅ A paired phone reconnects without pairing again.
- ✅ Connecting a phone that isn't paired is refused on the screen channel.
- ✅ Discovery uses Bonjour, a typed address, or USB through an adb port
  forward. The phone listens on fixed port 47123.
- ✅ The link survives restarts: a boot and app-update receiver restarts it.
  Tested after a reinstall.
- ✅ If the link is switched off on the phone while it is on USB or wireless
  debugging, the Mac says so and turns it back on with one click
  (`StartLinkReceiver`, which only the adb shell can call). Tested on the
  emulator.
- ✅ The Mac's Settings warn when macOS refuses or hides McAnLink's
  notifications, with a button to the right System Settings page.
- 🟡 Bluetooth LE presence: a rotating HMAC token, with a vector test shared by
  both sides. RSSI thresholds of −75 and −90 dBm have not been measured on
  hardware.
- ⛔ Protobuf on the wire. JSON envelopes inside TLS are kept on purpose
  because they are simpler to debug and fast enough; `proto/` documents the
  schema.
- ⛔ The Mac identity key in the Keychain. It is still a 0600 file in
  Application Support. Ad-hoc signed builds would trigger Keychain prompts on
  every rebuild.

## Phase 1 · Everyday link

- ✅ Notifications mirrored with icons, plus reply, dismiss and actions from the
  Mac and macOS Notification Center.
- ✅ Per-app and per-Mac notification filters.
- 🟡 Replies only work with apps whose notifications offer an inline reply.
- ✅ Phone status in the menu bar: battery, network, signal, ringer, Do Not
  Disturb. Media controls and "Ring phone" are built.
- 🟡 Live updates (Android 16 progress notifications) appear in the menu bar
  and its icon.
- ✅ Clipboard sync. Mac → phone is automatic. Phone → Mac uses the Quick
  Settings tile, the notification action and the share sheet, as Android 10+
  requires.
- ✅ Continuing a page between devices. A phone link opens a Mac notification.
  The Mac sends the current Safari, Chrome, Arc, Edge or Brave tab to the
  phone.
- ✅ Files both ways. Mac → phone was tested and arrives in
  Download/McAnLink. Phone → Mac uses "Send to Mac" in the share sheet.
- ✅ Recent photos (up to 300) grouped by day. Click to select, tick a day to
  select all of it, then "Download to…" a recent folder or any folder (names
  and dates kept, nothing overwritten). Double-click opens a photo; dragging
  one to Finder saves it there.
- 🟡 Auto-lock the Mac when the phone walks away (`pmset displaysleepnow`).
- 🟡 Hotspot: the phone shares its saved name and password, and the Mac joins
  with `networksetup`. Android doesn't let apps switch tethering on, so the
  phone shows a one-tap prompt instead.

## Phase 2 · Messages and calls

- ✅ SMS conversations, threads and sending, with live refresh. Tested by
  injecting an SMS into the emulator.
- ✅ Calls: ringing and active states reach the Mac, with Answer and Decline
  notifications. Tested by injecting an incoming call.
- ✅ Dial, answer and hang up through Telecom.
- ✅ Call log.
- ✅ Contact names.
- ⛔ Call audio on the Mac over Bluetooth hands-free. It needs
  IOBluetoothHandsFreeDevice and a paired phone to test. Audio stays on the
  phone.
- ✅ Focus sync. The Mac sets the phone's Do Not Disturb. The phone's Do Not
  Disturb runs two Mac Shortcuts the person creates.
- ⛔ Earbud switching (Fast Pair). Not possible for third-party apps.

## Phase 3 · Screen, camera and Finder

- ✅ Phone screen on the Mac. MediaProjection feeds hardware H.264, which the
  Mac's AVSampleBufferDisplayLayer decodes. Tested: 201 frames in about 10
  seconds at 576×1280.
- ✅ Control from the Mac through an accessibility service: tap, swipe, scroll,
  type, Back, Home, Recents and the notification shade. Tested with a swipe
  and Home.
- 🟡 Insert from phone: photo, ML Kit document scan or sketch, put on the Mac
  pasteboard.
- ✅ The phone camera in a Mac window through scrcpy (Power mode).
- ⛔ The phone as a system webcam. It needs a CoreMediaIO Camera Extension
  built with Xcode and signed with a Developer ID.
- ⛔ Phone storage in Finder. It needs a File Provider extension with the same
  Xcode and Developer ID requirements.

## Phase 4 · Trust and power mode (opt-in)

- ✅ Power mode through scrcpy: a full-control window, single apps in their own
  Mac windows on a virtual display, the camera, and automatic clipboard.
- ✅ Wireless debugging pairing from the Mac.
- ✅ View and control your phone (formerly "Connect without the cable"): one click over USB grants the phone app
  WRITE_SECURE_SETTINGS and removes the 7-day adb timeout; the phone then keeps
  wireless debugging on while linked and the Mac joins it over mDNS. Tested by
  turning it off and restarting the phone app: it came back and the Mac rejoined.
- ✅ Phone camera in the side panel over adb with Capture (decodes the
  current frame; copied and saved to Downloads/McAnLink).
- ✅ Optional permissions from the Mac (Allow or Skip each) and a Contacts screen.
- ✅ Phone screen and apps inside the McAnLink window over USB or wireless
  debugging: the Mac runs scrcpy's server through adb and decodes its stream
  itself, so the phone never asks to share. Apps open alone on a phone-shaped
  virtual display. MediaProjection is the fallback without adb.
- ✅ Apps manager: every launcher app with version, install date, and (with
  Usage access) last opened, time used in 30 days and size; least-used and
  unused-in-30-days insights; multi-select uninstall (Android confirms each, or
  in one go over adb); double-click opens the app in a Mac window (Power mode)
  or on the phone screen view.
- 🟡 Unlock the Mac with the phone, experimental. The phone signs a fresh
  challenge with a biometric-bound Keystore key. The Mac checks it and types
  the Keychain-stored password through Accessibility. macOS may block typing
  at the lock screen.
- ⛔ sudo approval through PAM. Installing a system PAM module is out of scope
  for an app.
- ⛔ Hotspot toggle through Shizuku. It needs the Shizuku app.

## Phase 5 · Reach and distribution

- ✅ The direct Android build and the Mac app check the
  McAnLink repo (it must be public for them to see releases) and ask to update; both download and install in
  place. A Nightly builds switch also offers pre-release builds.
- ⛔ Off-Wi-Fi relay. It needs a hosted server.
- ⛔ Sidecar-style second display. It needs private CGVirtualDisplay work; not
  started.
- ⛔ Notarization, Mac App Store, Play Store, Homebrew cask. These need Apple
  and Google developer accounts and a public repository.

## Not possible (do not plan for these)

- System Handoff with Android 17 "Continue On", which is Android-to-Android
  only.
- Call audio over Wi-Fi.
- Switching tethering on without elevation.
- The per-app streaming system role.
- Mac-side UWB ranging.
- The Mac acting as a Bluetooth keyboard.
- Fast Pair audio switching.
- FileVault pre-boot unlock.
- Apple Watch-grade unlock integration.
- RCS for third-party apps.
