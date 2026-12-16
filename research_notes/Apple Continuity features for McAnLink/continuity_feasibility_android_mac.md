# Apple Continuity-style features for McAnLink (Android app + macOS app): feasibility as of late 2026

Researched 2026-11-29. Tags: **[3P]** possible for ordinary third-party apps; **[ELEV]** possible only with ADB/Shizuku/root or other elevated setup; **[NO]** not possible.
Phone Link basics (SMS, notifications, calls, file transfer, mirroring, webcam via CoreMediaIO) were covered in the earlier round and are not repeated here.
Note on sourcing: about 17 searches/fetches were run. Claims that rest on background knowledge and were not re-verified this round are kept in Inferences or Gaps and labelled that way.

## Proximity awareness (BLE, CompanionDeviceManager, RSSI, UWB) for auto-connect and auto-lock

### Takeaway
[3P] on both sides. Android's CompanionDeviceManager (CDM) presence API, which gained BLE appear/disappear events in API 36 (Android 16), is the right phone-side primitive. On the Mac, CoreBluetooth scanning with RSSI thresholds is the proven approach (BLEUnlock). The main precedent problem is that BLEUnlock needs a static or resolvable MAC, which Android phones do not give. McAnLink should identify the phone by its own GATT service UUID or by a rotating authenticated advertisement payload, not by MAC address.

### Cited Findings
- `CompanionDeviceManager.startObservingDevicePresence(ObservingDevicePresenceRequest)` is the current overload. The `String deviceAddress` overload is deprecated as of API 36. `ObservingDevicePresenceRequest.Builder.setAssociationId(int)` targets an association. — [CompanionDeviceManager reference](https://developer.android.com/reference/android/companion/CompanionDeviceManager)
- `DevicePresenceEvent.EVENT_BLE_APPEARED` and `EVENT_BLE_DISAPPEARED` were added in API 36 and are delivered through `CompanionDeviceService.onDevicePresenceEvent(...)`. — [DevicePresenceEvent](https://developer.android.com/reference/android/companion/DevicePresenceEvent)
- The Android background-BLE guide recommends CDM presence plus `REQUEST_COMPANION_RUN_IN_BACKGROUND` and `CompanionDeviceService`, or alternatively a foreground service of type `connectedDevice`. — [BLE background communication](https://developer.android.com/develop/connectivity/bluetooth/ble/background)
- AOSP describes the presence monitor as tracking "nearby" status for BLE devices and connection status for classic Bluetooth devices. — [AOSP commit (e/OS mirror)](https://gitlab.e.foundation/e/os/android_frameworks_base/-/commit/22463fde57eb5e3256cae1fbb4c57ab0fb0f1773)
- BLEUnlock, the main macOS precedent, uses separate "Unlock RSSI" and "Lock RSSI" thresholds plus "Delay to Lock" and "No-Signal Timeout", and has a Passive Mode because of interference. Its README warns that 2.4 GHz Wi-Fi can interfere. — [ts1/BLEUnlock](https://github.com/ts1/BLEUnlock)
- BLEUnlock requires a device with a static MAC that transmits periodically. Apple devices on the same Apple ID resolve to their public address. Devices whose MAC changes, which in practice means Android, are not supported. — [ts1/BLEUnlock](https://github.com/ts1/BLEUnlock)

### Inferences
- Phone side: start a BLE advertiser (`BluetoothLeAdvertiser`) with a McAnLink service UUID and a payload that rotates with an HMAC over a time counter under the pairing key. The Mac's CoreBluetooth `scanForPeripherals(withServices:)` can then recognise the phone despite Android MAC randomisation. CDM presence covers the reverse direction (phone notices the Mac) if the Mac app advertises as a CBPeripheralManager.
- RSSI is noisy (body blocking, pocket, interference, as BLEUnlock's own caveats show). Use hysteresis, two thresholds, a moving average and a delay before locking. Never use proximity alone to unlock without a cryptographic step.
- UWB, from background knowledge (not re-verified): Android has `androidx.core.uwb` (Jetpack UWB) on UWB-capable phones. Apple exposes UWB only through NearbyInteraction on iPhone and Apple Watch, and gives Macs no UWB hardware or API. Mac-side UWB ranging is therefore **[NO]**.
- Battery: a low-duty-cycle advertiser plus CDM presence (which the system schedules) is the cheapest phone-side option. Avoid continuous scanning on the phone.
- Mac side needs only the Bluetooth TCC prompt (`NSBluetoothAlwaysUsageDescription`) and works in the Mac App Store sandbox with the `com.apple.security.device.bluetooth` entitlement (background knowledge).

### Gaps
- No measured data found on Android-to-Mac RSSI distance accuracy or advertiser battery cost.
- Exact CDM BLE presence detection latency and range are not documented.

## Unlock the Mac with the phone, and approve password prompts

### Takeaway
Locking is easy **[3P]**. Unlocking the screen lock has three routes. Typing the stored password via Accessibility (BLEUnlock's model) is **[3P, Developer ID only]**. An authorization plugin is **[ELEV: admin install, fragile, not App Store]**. Using Apple Watch Unlock or Touch ID-style "Unlock with" is **[NO]**, because it is private. No Android-capable commercial precedent exists: Unlox (formerly MacID) and Near Lock are iPhone-only.

### Cited Findings
- BLEUnlock stores the user's login password in the Keychain (access set to "Always Allow") and needs Accessibility permission "to unlock the locked screen". It requires macOS 10.13+. Its copyright line covers 2019-2022, and it had 77 open issues when checked. — [ts1/BLEUnlock](https://github.com/ts1/BLEUnlock)
- BLEUnlock's "intruded" detection works only if a password is required immediately after sleep. — [ts1/BLEUnlock](https://github.com/ts1/BLEUnlock)
- Unlox's App Store listing requires an iOS device with BLE running iOS 11.2+. It unlocks the Mac using Touch ID, Face ID, passcode or Apple Watch. No Android client was found. — [Unlox App Store](https://apps.apple.com/gb/app/unlox/id1313188193); [MacID listing](https://apps.apple.com/in/app/macid/id948478740)
- Authorization plugins are installed in `/Library/Security/SecurityAgentPlugins/`. On macOS 14.0 a bug (r. 112013559) stopped third-party plugins from hiding the desktop at screen unlock. It was fixed in 14.1b3. — [Apple Developer Forums 737268](https://developer.apple.com/forums/thread/737268)
- Developers make the lock screen invoke plugins by changing the `system.login.screensaver` rule to `authenticate-session-owner-or-admin`. One side effect is a black screensaver. — [Apple Developer Forums 739038](https://developer.apple.com/forums/thread/739038)
- Per a DTS answer quoted on the forums, authorization plugins cannot use Touch ID. Newer threads report breakage on macOS 26/27, and `SFAuthorizationPluginView` returns nil at the active-session lock screen on non-MDM Macs. — [Forums 819454](https://developer.apple.com/forums/thread/819454); [Forums 851093](https://developer.apple.com/forums/thread/851093); [Forums 857011](https://developer.apple.com/forums/thread/857011)

### Inferences
- Recommended design: the phone signs a nonce with a non-exportable Android Keystore key gated by `BiometricPrompt` (`setUserAuthenticationRequired(true)`, StrongBox where available). The Mac verifies the signature against the public key it stored at pairing. Only then does it release the Keychain password and type it via `CGEventPost` (Accessibility TCC). This beats BLEUnlock's proximity-only model because a human approves each unlock. Developer ID only, because App Store review is unlikely to accept an app that types the login password.
- sudo / admin prompts: a custom PAM module (a pam_tid analog) in `/etc/pam.d/sudo_local` (macOS 14+ background knowledge) could call the Mac agent, which asks the phone to approve. This is **[ELEV]** (admin install, outside the App Store). GUI authorization dialogs (SecurityAgent) can only be reached through an authorization plugin with rule edits, which is fragile per the threads above.
- LocalAuthentication cannot register an external authenticator, so phone-based approval cannot appear as a "Use Apple Watch"-style option (background knowledge).
- FileVault pre-boot unlock is **[NO]** for any third-party app.

### Gaps
- Not verified whether BLEUnlock still works on macOS 26 (Tahoe), or whether Apple has further restricted synthetic keystrokes into loginwindow.
- No Android-supporting Mac unlock app was found. "Bluetooth Screen Lock" and Near Lock were not checked in detail this round.

## Passkeys / sign-in on the Mac using the Android phone

### Takeaway
This already works without McAnLink. FIDO hybrid (the former caBLE) lets an Android phone act as a cross-device authenticator for Chrome and Safari on macOS through the QR-code-plus-BLE flow. McAnLink adds little. At most it could deep-link the phone into the flow, which the OS already handles.

### Cited Findings
- No new sources were fetched this round; see Gaps.

### Inferences
- Background knowledge, to be re-verified: hybrid transport shows a QR code on the Mac, the phone scans it, and a BLE advertisement proves physical proximity while the CTAP data goes through a cloud tunnel. Chrome and Safari on macOS both offer "use a phone or tablet" and accept Android (Google Password Manager) passkeys. After the first QR scan, Chrome can remember a linked Android phone and skip the QR code. A third-party app cannot insert itself into this flow except as an Android Credential Manager provider.
- **[3P]** only in the sense that McAnLink could be a Credential Manager passkey provider on Android. That is a separate product (a password manager), not a Continuity feature.

### Gaps
- FIDO Alliance and Apple docs on hybrid were not fetched this round. Treat the description above as unverified background.

## Handoff equivalent (continue a URL or activity between phone and Mac)

### Takeaway
Android 17 shipped a real system feature, "Continue On" (API 37). It is Android-to-Android only (mobile to tablet at launch), so a Mac cannot be a target **[NO for system integration]**. A URL-level Handoff is **[3P]**. Phone to Mac uses a share-sheet target, plus a notification or Quick Settings tile that sends the last shared URL. Mac to phone reads the frontmost browser tab via AppleScript (Automation TCC).

### Cited Findings
- Continue On is new in Android 17 (API level 37). It lets users "start an Android app on one Android device and then transition to another device in their Android ecosystem". Sender and receiver are both defined as Android devices. — [Continue On overview](https://developer.android.com/develop/better-together/continue-on)
- At launch it supports mobile-to-tablet transitions. The tablet taskbar suggests the most recent phone app. Modes are activity deeplink handoff, app-to-web fallback and direct-to-web handoff. — [Continue On overview](https://developer.android.com/develop/better-together/continue-on)
- API names: `setHandoffEnabled()` per activity, `onHandoffActivityRequested()` returning `HandoffActivityData`, and `setFallbackUri()` for a web fallback opened in the default browser. — [9to5Google](https://9to5google.com/2026/02/13/android-17-handoff/); [heise](https://heise.de/-11177581). (The API names come from press and a DEV post, not from the reference page fetched here.)
- A third-party post says testing needs two Pixels on the Android Beta and the Cross-Device Services public beta. Not verified against Google docs. — [DEV Community](https://dev.to/mr_manushukla/android-17-continue-on-4-apis-to-ship-cross-device-handoff-in-2026-11gh)

### Inferences
- Because apps that adopt Continue On expose a fallback web URI, a system-level hook could in theory turn the handoff into "open this URL on the Mac". But the handoff surface is system-owned, and no public API was found that lets a third-party app subscribe to handoff suggestions **[NO]**.
- Phone-side practical options (background knowledge): an `ACTION_SEND` share target for text/plain URLs is **[3P]**. Reading Chrome's current URL needs an AccessibilityService that reads the URL bar, which is **[3P but Play policy-risky]**: Play's Accessibility API policy restricts non-accessibility use and requires a prominent disclosure. `UsageStatsManager` (special access `PACKAGE_USAGE_STATS`) gives the foreground app but no URL.
- Mac side (background knowledge): `NSWorkspace.shared.frontmostApplication`, then AppleScript `tell application "Google Chrome" to get URL of active tab of front window` or the Safari equivalent. This needs the Automation (Apple Events) TCC prompt and, in the sandbox, the `com.apple.security.automation.apple-events` entitlement with a scripting-targets temporary exception, which App Review often questions. Opening on the Mac is just `NSWorkspace.open(url)`. `NSUserActivity` Handoff is Apple-account-only **[NO]**.
- Precedents (background knowledge): KDE Connect "Share" sends URLs that open in the browser. Pushbullet pushes links. Microsoft Phone Link "Resume" / Cross Device Resume on Windows 11 works with select Android apps.

### Gaps
- Whether Google Cross-Device Services will ever accept non-Android receivers (ChromeOS, Windows) was not found.

## Universal Clipboard equivalent

### Takeaway
Mac side is **[3P]**: poll `NSPasteboard.changeCount`. macOS's new pasteboard privacy gate ("Paste from Other Apps" TCC) means programmatic reads may prompt, so a clipboard-sync app must have the user grant it once. Phone side, background reads remain blocked since Android 10. The best UX is an explicit "send clipboard" action (share target, Quick Settings tile, notification action). Automatic capture is only possible with a custom IME (**[3P]**, intrusive) or Shizuku/ADB appops (**[ELEV]**).

### Cited Findings
- Apple previewed pasteboard privacy in macOS 15.4. New APIs let apps check pasteboard types without reading contents. An `accessBehavior` property on NSPasteboard reports always allowed, never allowed or ask. The alert fires only for reads not caused by a paste-related UI action. — [Michael Tsai](https://mjtsai.com/blog/2025/05/12/pasteboard-privacy-preview-in-macos-15-4); [9to5Mac](https://9to5mac.com/2025/05/12/macos-16-clipboard-privacy-protection/); [MacRumors](https://www.macrumors.com/2025/05/12/apple-mac-apps-clipboard-change/)
- Shipping status in macOS 26 is reported inconsistently. One report says it was absent unless enabled via defaults. A later one says there is a "Paste from Other Apps" section in Privacy & Security (`x-apple.systempreferences:com.apple.preference.security?Privacy_Pasteboard`), resettable with `tccutil reset Pasteboard`. — [Michael Tsai, Apr 2026 update](https://mjtsai.com/blog/?p=51478)
- As of macOS 26 beta 4 there was no MDM setting for pasteboard privacy (FB19085787). — [Apple Developer Forums 794560](https://developer.apple.com/forums/thread/794560)

### Inferences
- Mac: keep polling `changeCount` (that alone does not read contents). Use the new type-detection APIs to decide what to fetch, read on change, and walk the user through granting "Paste from Other Apps" in onboarding. Writing to the pasteboard is not gated.
- Android options (background knowledge, not re-verified this round):
  - Foreground read is allowed when the app has focus or is the default IME.
  - Option (a): a Quick Settings tile that briefly opens a transparent activity to read the clipboard **[3P]**.
  - Option (b): a "Send clipboard" action on a persistent notification that opens a similar activity **[3P]**.
  - Option (c): a share-sheet target for selected text and images **[3P]**.
  - Option (d): a custom IME **[3P]**, but users must switch keyboards, so it is a poor fit.
  - Option (e): Shizuku/ADB `appops set <pkg> READ_CLIPBOARD allow`, or `READ_LOGS` to watch the clipboard-denied log line and then pop an activity, as KDE Connect's documented ADB workaround does **[ELEV]**.
- Mac to phone writes are always allowed (`ClipboardManager.setPrimaryClip`). Android 13+ shows a clipboard toast.

### Gaps
- Apple's final macOS 26.x behaviour and the default `accessBehavior` were not confirmed from Apple documentation.

## AirDrop-like quick share

### Takeaway
As of late 2026 a Mac can natively AirDrop with many Android phones, with no Mac app at all, through Google's Quick Share-AirDrop interop: Pixel 9 and later (not 9a), Galaxy S24/S25/S26, and several Chinese flagships, with more rolling out. The Mac must set AirDrop to "Everyone (10 minutes)". For other phones, NearDrop and QuickDrop implement Quick Share on the Mac. McAnLink should register its own Android share target and treat AirDrop/Quick Share as complementary.

### Cited Findings
- Google launched Quick Share-AirDrop interop on Pixel 10 in November 2025 and extended it to Pixel 9 in February 2026. Apple is not involved. iPhone and Mac users must set AirDrop to "Everyone for 10 minutes". — [MacRumors Feb 2026](https://www.macrumors.com/2026/02/11/airdrop-quick-share-interoperability-more-phones/); [MacRumors Pixel 9](https://www.macrumors.com/2026/02/17/android-iphone-airdrop-pixel-9-support/)
- Google's help page says receiving from iPhone, iPad or macOS needs a Pixel 9 or later, excluding the Pixel 9a. Macs work as both sender and receiver, and files land in Downloads on the Mac. — [Google Quick Share help](https://support.google.com/pixelphone/answer/9286773); [Android Authority hands-on](https://www.androidauthority.com/pixel-iphone-mac-quick-share-airdrop-hands-on-3618236/); [BGR](https://bgr.com/2032430/how-to-use-google-quick-share-airdrop-with-ipad-mac)
- The expansion covered the Galaxy S26, then the Oppo Find X9 Ultra and Vivo X300 Ultra. A June 2026 drop added the Xiaomi 17T Pro, OnePlus 15T, Galaxy S25/S24 and Honor Magic V6. The Motorola Razr Fold 2026, Oppo Find X8 and Honor Magic8 Pro were announced as next. Google said "most Android phones" would get it later in 2026. — [MacRumors Jun 2026](https://macrumors.com/2026/06/02/google-airdrop-support-more-android-phones); [9to5Google May 2026](https://9to5google.com/2026/05/12/google-bringing-airdrop-support-most-android-phones-later-this-year/); [Beebom](https://gadgets.beebom.com/news/google-brings-airdrop-support-in-quick-share-to-more-android-smartphones)
- NearDrop (grishka) is a partial, Wi-Fi LAN-only Quick Share implementation for macOS. It added Mac-to-Android sending and QR-code sending in 2025. The README notes an issue after a Quick Share update with "no known workaround". QuickDrop (Mac App Store) describes itself as an improved NearDrop. — [grishka/NearDrop](https://www.github.com/grishka/NearDrop); [Android Authority](https://www.androidauthority.com/neardrop-adds-qr-code-support-3585455); [QuickDrop App Store](https://apps.apple.com/kg/app/quickdrop-share-from-android/id6740147178?mt=12)

### Inferences
- McAnLink does not need its own AirDrop. It should detect whether the paired phone supports AirDrop interop and, if so, say so in the UI. Its own "Send to Mac" Android share target remains valuable because it is account-paired with no "Everyone" visibility toggle, and it works on any Android phone and over the existing McAnLink link. Direct Share can be done with sharing shortcuts (`ShortcutManagerCompat` with share-target categories). `ChooserTargetService` is deprecated (background knowledge).
- Bundling Quick Share protocol code (NearDrop is GPL-3.0, per background knowledge; check the licence) would complicate McAnLink's licensing.

### Gaps
- An exhaustive list of supported phones as of November 2026 was not found. The newest coverage found is from June 2026.

## Instant Hotspot equivalent

### Takeaway
Mac-side join is **[3P]**: CoreWLAN `associate(to:password:)`. On macOS 14+ the SSID is hidden unless the app has Location authorization. Phone-side "turn on hotspot" is **[NO]** for normal apps (TETHER_PRIVILEGED is a system permission) and **[ELEV]** with Shizuku (precedent: the "delta" app plus Shizuku). The fallback is deep-linking the user to the tethering Settings screen. The phone app can send the hotspot SSID and password to the Mac only if the user types them or shares them by QR.

### Cited Findings
- Since macOS Sonoma, CoreWLAN returns nil SSID/BSSID unless Location Services is on and the calling app is authorized. Apple engineers called this deliberate. — [Forums 732431](https://developer.apple.com/forums/thread/732431); [Forums 769950](https://developer.apple.com/forums/thread/769950)
- Daemons cannot get the Location privilege, and no entitlement bypasses it. A LaunchAgent with Location granted still saw nil SSID on macOS 26.3 (Feb 2026). — [Forums 816619](https://developer.apple.com/forums/thread/816619); [Forums 833749](https://developer.apple.com/forums/thread/833749)
- Sonoma beta CWNetwork objects with nil SSID crashed `associateToEnterpriseNetwork`. — [Forums 734579](https://developer.apple.com/forums/thread/734579)
- Android starts hotspot tethering through `TetheringManager#startTethering`. — [AOSP Wi-Fi hotspot (Soft AP)](https://source.android.com/docs/core/connect/wifi-softap)
- Hotspot automation workaround: Shizuku plus the "delta" app (supershadoe/delta) enables advanced hotspot control, callable via intents from Tasker. VPNHotspot (root) offers a temporary-hotspot system configuration on Android 11+. — [wireless-helper issue #42](https://github.com/andreknieriem/wireless-helper/issues/42); [Mygod/VPNHotspot](https://www.github.com/Mygod/VPNHotspot)

### Inferences
- Mac app flow:
  1. Request Location (`CLLocationManager`) from the GUI app, not from a helper.
  2. Run `CWWiFiClient.shared().interface()?.scanForNetworks(withName:)`.
  3. Call `associate(to:password:)`. The sandbox needs the `com.apple.security.network.client` entitlement. In the Mac App Store, CoreWLAN association is believed to work (background knowledge, not verified).
- Phone side (background knowledge):
  - `LocalOnlyHotspot` gives a random SSID and passphrase but no upstream internet, so it is useless for this.
  - `startTethering` needs `TETHER_PRIVILEGED` (signature|privileged).
  - With Shizuku (shell UID), `cmd wifi start-softap <ssid> wpa2 <pass>` or a `TetheringManager` call via a hidden-API binder is feasible. This was not confirmed in sources this round.
  - Reading the phone's own hotspot config (`getSoftApConfiguration`) is also privileged, so the user enters the hotspot password once in McAnLink, or Shizuku reads it.
- Wi-Fi password sharing (background knowledge): Android apps cannot read saved networks (`getConfiguredNetworks` returns empty for non-system apps since Android 10). The system Settings "Share" QR (`WIFI:T:WPA;S:..;P:..;;`) can be scanned by the Mac app through Continuity-free camera input, or the user can share it via a screenshot or the share sheet.

### Gaps
- No confirmed source for `cmd wifi start-softap` behaviour under Shizuku on Android 16/17.

## Phone as webcam with extras (Desk View / Center Stage) and "Insert from phone"

### Takeaway
All are **[3P]**. Center Stage-like framing is a crop driven by ML Kit face detection on the phone, or Vision face rectangles on the Mac. Desk View is an ultra-wide or tilted feed plus a perspective warp. "Insert from Android" can be offered through the macOS Services menu and a drag-and-drop or paste flow. Apple's `NSMenuItem` "Import from iPhone" (Continuity Camera) cannot be extended **[NO]**.

### Cited Findings
- No new sources were fetched for this section this round; see Gaps.

### Inferences
- Background knowledge:
  - The ML Kit Document Scanner API (`GmsDocumentScanning`, Play services) returns cleaned JPEG/PDF output with no camera permission needed in the app.
  - ML Kit Face Detection runs on-device.
  - On the Mac, an `NSServices` entry in Info.plist (for example "Insert Photo from Android") can return data to the calling app's selection via `NSPasteboard` when the service has `NSReturnTypes`. This works in sandboxed apps.
  - Simplest UX: the phone captures, the Mac writes the image to the pasteboard, and McAnLink sends ⌘V or tells the user to paste.
- Desk View: Apple uses the iPhone ultra-wide plus a perspective correction. McAnLink can open the phone's ultra-wide camera with Camera2/CameraX (where the OEM exposes it) and apply a homography on the Mac with Core Image (`CIPerspectiveCorrection`).

### Gaps
- No current sources fetched on DroidCam or Camo framing features as precedents.

## Phone or tablet as a second display (Sidecar) and Universal Control

### Takeaway
Extended display: the only way to create a real extra macOS display is the private `CGVirtualDisplay` API. It works under Developer ID (BetterDisplay-style) but is **[NO] for the Mac App Store** and can break between OS releases. The supported alternative is a DriverKit display driver, which needs an Apple-granted entitlement. Universal Control-like control: capturing Mac input is **[3P]** (CGEventTap, Input Monitoring/Accessibility TCC, Developer ID). Injecting it on Android needs an AccessibilityService (gestures only, no real keyboard), which is **[3P, Play-policy-risky]**, or Shizuku/ADB `input` injection **[ELEV]**. A Mac pretending to be a BLE HID keyboard is **[NO]**, because CoreBluetooth refuses to publish the HID service 0x1812.

### Cited Findings
- `CGVirtualDisplay` is private CoreGraphics API that every third-party virtual-display app on macOS uses. The public route is a DriverKit extension needing an Apple-granted entitlement. App Review rejects private-API use. — [go-macos/virtualdisplay](https://pkg.go.dev/github.com/go-macos/virtualdisplay)
- Private APIs "may change between macOS versions". — [VirtualDisplayKit](https://gh.r-mj.com/xocialize/VirtualDisplayKit)
- An Apple Developer Forums thread asking for a supported public API to create a desktop display shows none. — [Forums 842949](https://developer.apple.com/forums/thread/842949)
- ScreenCaptureKit has reported problems distinguishing virtual displays. — [Forums 786829](https://developer.apple.com/forums/thread/786829)
- Publishing HID service 0x1812 with CBPeripheralManager fails with "The specified UUID is not allowed for this operation". A keyboard-emulator project says Core Bluetooth has disallowed it since about macOS 10.11. Classic HID (0x1124) also failed after Catalina. — [ArthurYidi/Bluetooth-Keyboard-Emulator](https://www.github.com/ArthurYidi/Bluetooth-Keyboard-Emulator); [Forums 773065](https://www.developer.apple.com/forums/thread/773065)

### Inferences
- Sidecar-like pipeline: create a `CGVirtualDisplay` (Developer ID build), capture it with ScreenCaptureKit (Screen Recording TCC), encode with VideoToolbox HEVC/H.264, decode on Android with MediaCodec into a SurfaceView, and send touches back as CGEvents. Deskreen uses the same "capture a virtual or dummy display" idea, and Duet and Spacedesk are the commercial precedents (not verified in detail this round). A mirror-only fallback (no virtual display) is App Store-safe.
- Universal Control-like:
  - Mac: a `CGEventTap` at the screen edge (Input Monitoring plus Accessibility TCC). Hide the cursor, then forward deltas and keys over the network.
  - Android: `AccessibilityService.dispatchGesture` can tap and swipe but cannot type arbitrary keys into every field. `InputConnection` via a custom IME can type.
  - With Shizuku: `input` commands, or `InputManager.injectInputEvent` via the shell UID, give full fidelity.
  - Alternative: Android *can* act as a BLE HID host. A cheap USB or BLE dongle (ESP32 HID bridge) could make the Mac look like a real keyboard to the phone, at the cost of extra hardware.
- Precedents: Barrier, Input Leap and Deskflow have no Android client (background knowledge). Samsung Multi Control is Galaxy Book plus Galaxy phone/tablet only. No open-source Mac-to-Android Universal Control was confirmed this round.

### Gaps
- Not verified whether Duet Display's current Mac app uses CGVirtualDisplay or a DriverKit extension, or whether BetterDisplay is notarized-only.

## Live Activities equivalent (Android 16 Live Updates mirrored to the Mac menu bar)

### Takeaway
**[3P]**. A NotificationListenerService already receives every notification. Promoted Live Updates can be recognised by `Notification.FLAG_PROMOTED_ONGOING`, by the `ProgressStyle` template, and by the `EXTRA_REQUEST_PROMOTED_ONGOING` extra. The Mac shows them in an `NSStatusItem` or menu-bar extra. Media notifications are excluded from promotion and should be handled separately.

### Cited Findings
- `Notification.ProgressStyle` (Android 16) is for progress-centric journeys such as rideshare, delivery and navigation. — [Progress-centric notifications](https://developer.android.com/about/versions/16/features/progress-centric-notifications)
- Promoted (Live Update) notifications need the manifest permission `POST_PROMOTED_NOTIFICATIONS` and must request promotion with `EXTRA_REQUEST_PROMOTED_ONGOING` or `NotificationCompat.Builder#requestPromotedOngoing`. They must be ongoing, have a title, use a supported style and set no custom content view. `Notification.FLAG_PROMOTED_ONGOING` tells whether a notification was promoted. Users can manage this via `Settings.ACTION_MANAGE_APP_PROMOTED_NOTIFICATIONS`. — [Create a Live Update notification](https://developer.android.com/develop/ui/views/notifications/live-update)
- Live Updates first appeared in Android 16 QPR1, and media playback notifications are not eligible. — [Android Authority](https://androidauthority.com/android-16-live-updates-music-player-3573487); [Android Authority demo](https://www.androidauthority.com/android-16-live-updates-demo-3528456)

### Inferences
- In `onNotificationPosted`, check `sbn.notification.flags and FLAG_PROMOTED_ONGOING`, or extras that hold ProgressStyle segments and points. Send title, short critical text (`setShortCriticalText`), progress and `when` chronometer values. Throttle updates, because rideshare apps update often. Older apps' ongoing notifications with `setProgress` and `FLAG_ONGOING_EVENT` can be mirrored too.

### Gaps
- Exact extra keys for ProgressStyle segments, as seen by listeners, were not verified.

## AirPlay-like media: phone casts to Mac, Mac audio to phone

### Takeaway
A Mac as a Google Cast receiver is **[NO] in practice**. Google certifies only Web receivers (running on Cast devices) and Android TV, and there is no maintained Mac receiver. A third-party protocol (FCast, or McAnLink's own stream) is **[3P]**. Mac audio to the phone is **[3P]** via ScreenCaptureKit audio capture or Core Audio process taps (macOS 14.2+, background knowledge), streamed to the phone.

### Cited Findings
- The Google Cast SDK supports sender apps for Android, iOS and Web, and receiver apps for Web and Android TV. — [Google Cast (Wikipedia, summarising Google docs)](https://en.wikipedia.org/wiki/Google_Cast)
- Open Screen's libcast is an open-source implementation of the Cast protocols. On macOS its receiver needs mDNS disabled because it does not integrate with Bonjour. — [openscreen cast README](https://chromium.googlesource.com/openscreen/+/ff6c5c90428d0c747d9bac2350aef3edb4e5f26c/cast/README.md)
- FCast is an open-source casting protocol with Mac and Android apps. ChromeCastCore (a Mac Cast sender library) is archived. CastSync pulls from Cast devices to a Mac and is not a receiver. — [AlternativeTo FCast](https://alternativeto.net/software/fcast); [ChromeCastCore](https://libraries.io/carthage/insidegui%2FChromeCastCore); [CastSync](https://apps.apple.com/us/app/castsync/id1334278434?l=en)

### Inferences
- A non-certified receiver would not appear in Android's system Cast picker without Google's authentication (device certificates, from background knowledge). The practical path is McAnLink's own "Play on Mac" action: share a media URL, or capture system audio with Android `AudioPlaybackCapture` (MediaProjection, and only for apps that allow capture). Macs as AirPlay receivers (macOS 12+) can be targeted from Android only through third-party AirPlay sender apps.

### Gaps
- No maintained open-source Cast receiver for macOS was found.

## Focus/DND sync, Find My phone, call handoff, auto-switching earbuds

### Takeaway
- Focus: Mac to phone is **[3P]**. The Mac reads Focus status through `INFocusStatusCenter` (Intents) and the phone sets DND with `NotificationManager.setInterruptionFilter`, which needs the user-granted "Do Not Disturb access".
- Phone to Mac is **[3P via workaround]**. No public API sets Focus, but the user can create a "Set Focus" shortcut that McAnLink runs with `shortcuts run`.
- Find My phone is **[3P]**: ring through a high-priority alarm stream, and locate through FusedLocationProvider. Background location needs justification under Play policy.
- Call handoff and earbuds switching are mostly **[NO]/[ELEV]**: apps cannot reliably drive HFP routing or Fast Pair multipoint switching.

### Cited Findings
- A Focus mode can be set from Terminal with `shortcuts run "<name>"` after the user creates a Shortcut that uses the Set Focus action. Third-party apps use this approach. — [heyfocus.com](https://heyfocus.com/blog/how-to-turn-on-mac-focus-mode-from-the-terminal); [Apple Shortcuts CLI support](https://support.apple.com/en-ng/guide/shortcuts-mac/apd455c82f02/mac)
- The `shortcuts run` exit code is 0 on success and 1 on error. Headless runs that hit a prompt will wait. — [blakecrosley.com](https://blakecrosley.com/guides/shortcuts)
- Focus modes can trigger shortcuts automatically on macOS, which allows reverse sync (Focus on, then a shortcut notifies McAnLink). — [O'Reilly, Take Control of Shortcuts](https://www.oreilly.com/library/view/take-control-of/9781947282483/text/ch009.xhtml)

### Inferences
- Background knowledge:
  - `INFocusStatusCenter` reports only "focused or not", not which Focus, and needs the Focus Status permission plus the Communication Notifications capability.
  - The user's Focus automation can instead call `open mcanlink://focus?on=Work`, which gives richer data.
  - Shipping a .shortcut file for the user to import is App Store-safe.
- Find My: `AudioAttributes.USAGE_ALARM` ringtone that overrides silent mode (DND bypass needs policy access). Location via `FusedLocationProviderClient.getCurrentLocation` (foreground service type `location`, or `ACCESS_BACKGROUND_LOCATION`). Google Find Hub already covers this, so McAnLink could simply link to it.
- Call handoff: the earlier round covered calling. Moving an active cellular call's audio to the Mac requires the Mac to be an HFP Hands-Free unit. macOS acts as an HFP AG/HF only for its own use, so this is **[NO]**. The Phone Link-style approach is a Mac Bluetooth HFP connection initiated by the user, or VoIP relay.
- Earbuds: Fast Pair multipoint switching is driven by the earbud firmware and Google's audio-switching logic. No public app API exists. Mac-side `IOBluetoothDevice.openConnection()` can force-connect earbuds that are already paired (Developer ID; background knowledge), which approximates "switch to Mac".

### Gaps
- Nothing was fetched this round on Fast Pair "audio switching" APIs or on `INFocusStatusCenter` limits.

## iCloud-like sync of photos, notes and passwords

### Takeaway
Photos are **[3P]**: Android MediaStore, then transfer, then PhotoKit `PHAssetCreationRequest` on the Mac (Photos add-only TCC; works in the App Store). Passwords are **[NO]** for direct sync: neither Google Password Manager nor Apple Passwords has a third-party sync API. CSV export/import and Chrome on the Mac are the routes. Chrome tabs already sync through a Google account in Chrome on the Mac.

### Cited Findings
- No new sources were fetched for this section; see Gaps.

### Inferences
- Background knowledge:
  - Android 14+ partial media access (`READ_MEDIA_VISUAL_USER_SELECTED`) affects whole-library backup, so the full `READ_MEDIA_IMAGES` grant is needed, and Play's Photo/Video permission policy requires justification for persistent access. Mac side: `PHPhotoLibrary.requestAuthorization(for: .addOnly)`.
  - Notes: no general interop. Export to Markdown files in a synced folder.
  - Passwords: Chrome on macOS can use Google Password Manager directly. Since macOS 15 the Apple Passwords app supports CSV import.

### Gaps
- No fetched sources for Photos/PhotoKit or the password export policies this round.
