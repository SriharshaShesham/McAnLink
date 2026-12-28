<p align="center">
  <img src="docs/images/readme_banner.png" alt="McAnLink: Bring your Android to your Mac" width="100%">
</p>

# McAnLink

**Bring your Android to your Mac.** Notifications, messages, calls,
contacts, photos, files, the clipboard, the phone's screen and its apps, all in
one native Mac app, in the spirit of Microsoft's Link to Windows and Apple's
iPhone–Mac Continuity.

Local network first and end-to-end encrypted. No account, no cloud relay.

> Status: **v1.0.6.** [`docs/roadmap.md`](docs/roadmap.md) marks every feature
> as tested end to end, built but not yet proven on real hardware, or not
> possible, with the reason.

<p align="center">
  <img src="docs/images/mac_home_dark.png" alt="McAnLink Home on the Mac, dark theme" width="49%">
  <img src="docs/images/mac_home_light.png" alt="McAnLink Home on the Mac, light theme" width="49%">
</p>

## Contents

- [Everything it does](#everything-it-does)
- [Screenshots](#screenshots)
- [How it works](#how-it-works)
- [Setup](#setup)
- [View and control your phone](#view-and-control-your-phone)
- [Privacy and security](#privacy-and-security)
- [What Android or macOS don't allow](#what-android-or-macos-dont-allow)
- [Build from source](#build-from-source)
- [Repository layout](#repository-layout)

## Everything it does

<p align="center">
  <img src="docs/images/feature_map.png" alt="Feature map: McAnLink at the centre, joined to each feature" width="90%">
</p>

### Home

- A dashboard for the phone at a glance:
  - **Phone card:** battery ring and charging state, model, Android version,
    storage used, Wi-Fi or mobile data, signal, ringer and Do Not Disturb.
  - **Now playing:** title, artist and app, with previous, play/pause and next.
  - **Tiles that open their section:** installed apps (and how many went unused
    for 30 days), storage, recent photos, unread messages, missed calls.
  - **Quick actions:** silence the phone, join its hotspot, ring it to find it,
    send the current browser tab.
- Live updates and incoming calls appear on top while they're happening.
- The **View and control your phone** setup and the **Optional permissions** list
  (see below).
- A **setup guide** on first launch for everything the phone needs: see
  [Setup](#setup).

### Notifications

- Every phone notification, mirrored to the app, the menu bar and macOS
  Notification Center.
- Reply inline, dismiss, or tap the notification's own actions from the Mac.
- One-time codes get a **Copy code** button.
- Choose which apps send notifications, per Mac.
- Sensitive notifications hidden by Android 15+ can be shown after a one-time
  setup.

### Messages

- SMS conversations with search, threads and live refresh.
- Send texts from the Mac and start new conversations.
- Contact names instead of numbers.

### Calls

- Incoming calls reach the Mac with **Answer** and **Decline**, in the app and in
  Notification Center.
- Dial from the Mac (from Contacts, Messages or the call log), and hang up.
- The call log with missed, incoming and outgoing calls.
- Call audio stays on the phone (see
  [What Android or macOS don't allow](#what-android-or-macos-dont-allow)).

### Contacts

- Search by name, number or email; favourites first.
- A contact card with every number and email, and Call, Message, Email and Copy
  buttons.
- Optional: Contacts asks for permission only when you open it, and you can say
  **Not now**.

### Photos and files

- Recent photos and videos in a grid: drag one out to save it, or drop pictures
  in to add them to the phone's gallery.
- Browse the phone's storage, download files, and drag files both ways between
  Finder and the phone.
- **Send to Mac** in the phone's share sheet.

### Clipboard

- Copy on the Mac, paste on the phone, automatically.
- Phone to Mac catches every copy, keyboard included, after a one-time setup
  over USB or wireless debugging. Without it, the share sheet, a Quick Settings
  tile and a notification action send it.

### Phone screen

- The phone's screen in the McAnLink window, decoded in hardware.
- Click to tap, drag to swipe, scroll, type, right-click for Back, plus Back,
  Home, Recents and notification-shade buttons.
- **No share prompts** when the phone is on USB or wireless debugging: the Mac
  runs scrcpy's server over adb and draws the stream itself. Without adb it
  falls back to Android's screen sharing, which asks each time.

### Apps

- Every app with its version, install date and, with Usage access, when it was
  last opened, time used in the last 30 days and size.
- Insights: unused in 30 days (select them all in one click), total app
  storage, least used.
- Select several apps and uninstall them, in one go over adb or confirmed one
  by one on the phone.
- **Double-click an app to open it beside the list**, alone on a phone-shaped
  display with no taskbar. Right-click to open it in its own Mac window instead.

### Camera

- **Take a photo** opens the phone's back camera in the side panel (over USB or
  wireless debugging). **Capture** (or Space) copies the picture and saves it to
  `~/Downloads/McAnLink`.
- **Insert from phone:** take a photo, scan a document or draw a sketch on the
  phone, and it lands on the Mac's clipboard.

### Continuity

- **Continue a page:** links move both ways between the phone and the Mac's
  Safari, Chrome, Arc, Edge or Brave.
- **Live updates:** rides, deliveries and timers (Android 16 progress
  notifications) in the Mac's menu bar.
- **Hotspot:** the Mac joins the phone's hotspot in one click.
- **Focus sync:** the Mac switches the phone's Do Not Disturb, and the phone's
  state can run Mac Shortcuts.
- **Presence:** Bluetooth LE notices when the phone is near, to connect
  automatically and lock the Mac when you walk away.
- **Unlock the Mac with the phone** (experimental): a fingerprint on the phone
  approves each unlock.

### The app itself

- A native Mac app with a Dock icon, a menu bar panel and Go and Phone menus.
  It opens maximized.
- **Peacock light, peacock dark, or follow macOS** (Settings › Appearance).
- Large, readable type; serif headings; gold hairlines.
- **Optional permissions:** each phone permission is listed with what it unlocks,
  with **Allow** and **Skip**. Nothing is shared until you allow it.
- **In-app updates:** the Mac app and the direct Android build check this
  repository's releases, ask, then download and install in place. **Nightly
  builds** can be turned on in Settings.

## Screenshots

| Messages | Contacts (light) |
| --- | --- |
| ![Messages on the Mac](docs/images/mac_messages.png) | ![Contacts on the Mac, light theme](docs/images/mac_contacts_light.png) |

| Apps | Notifications |
| --- | --- |
| ![Apps manager](docs/images/mac_apps.png) | ![Notifications](docs/images/mac_notifications.png) |

| Calls | Photos |
| --- | --- |
| ![Calls](docs/images/mac_calls.png) | ![Photos](docs/images/mac_photos.png) |

| Phone screen | Settings |
| --- | --- |
| ![Phone screen and Power mode](docs/images/mac_phone_screen.png) | ![Settings, dark](docs/images/mac_settings_dark.png) |

| Settings (light) | Menu bar | Pairing |
| --- | --- | --- |
| ![Settings, light](docs/images/mac_settings_light.png) | ![Menu bar panel](docs/images/mac_menubar.png) | ![Pairing code](docs/images/mac_pairing.png) |

On the phone:

| Home | What your Mac can do | Permissions |
| --- | --- | --- |
| ![Phone app home](docs/images/android_home.png) | ![Feature switches](docs/images/android_settings.png) | ![Permissions](docs/images/android_permissions.png) |

Mac screenshots use made-up sample data; phone screenshots come from the Android
emulator.

## How it works

<p align="center">
  <img src="docs/images/architecture.gif" alt="Architecture: the phone and the Mac, with discovery, the TLS control link, the screen stream over adb and Bluetooth presence lighting up in turn" width="90%">
</p>

- **The phone is the server.** A `connectedDevice` foreground service listens
  on port 47123 and advertises `_mcanlink._tcp` over Bonjour. Its identity is
  a P-256 key in the Android Keystore; the device id is a hash of that key.
- **The Mac is the client.** It pins the phone's key in TLS 1.3 and proves its
  own identity by signing a challenge. Nothing is parsed before both sides are
  authenticated.
- **Messages are JSON** inside TLS, documented in
  [`docs/protocol.md`](docs/protocol.md) and
  [`proto/mcanlink.proto`](proto/mcanlink.proto).
- **The screen** comes over adb from scrcpy's server when the phone is on USB
  or wireless debugging (no prompts), or over a second TLS channel from
  Android's MediaProjection otherwise. Either way it is hardware H.264, decoded
  by the Mac's VideoToolbox.
- **Bluetooth LE** carries a rotating presence token so the Mac knows the phone
  is near.

### First-time pairing

<p align="center">
  <img src="docs/images/flow_pairing.gif" alt="Pairing flow: the phone is found, TLS is pinned, the Mac signs a challenge, both screens show the same six-digit code, both confirm" width="90%">
</p>

Both screens show the same six-digit code; confirm on both. After that the phone
reconnects without asking again.

## Setup

You need:

- a Mac with macOS 14 or later;
- an Android phone with Android 10 or later;
- both on the same Wi-Fi network;
- a USB cable that carries data, for the one-time setup.

The first time McAnLink opens, a **setup guide** walks through the steps below
and ticks them off as it sees them. Open it again from **Phone › Setup Guide**.

### 1. Install on the Mac

```sh
brew install --cask SriharshaShesham/tap/mcanlink
brew install scrcpy
brew install --cask android-platform-tools
```

The last two are for the phone screen without prompts, apps, the camera and USB.
Without Homebrew, download `McAnLink-…-macOS.zip` from the
[latest release](https://github.com/SriharshaShesham/McAnLink/releases/latest),
unzip it into **Applications**, and the first time right-click it and choose
**Open** (it's ad-hoc signed).

### 2. Samsung Galaxy: turn off Auto Blocker

Recent Galaxy phones have **Auto Blocker**, on by default on newer models. It
stops apps from outside the Galaxy Store and Play Store from installing, and can
block USB debugging. Before going on, open **Settings › Security and privacy ›
Auto Blocker** and switch it off. You can switch it back on after setup; turn it
off again to install an update by hand or to use the cable.

Other phones: skip this step.

### 3. Install on the phone

1. On the phone, download `McAnLink-…-android-direct.apk` from the
   [latest release](https://github.com/SriharshaShesham/McAnLink/releases/latest).
2. Open it. If Android asks, allow your browser (or file manager) to **install
   unknown apps**, then tap **Install**.
3. Open McAnLink and tap **Start link**.

### 4. Turn on Developer options and USB debugging

1. Open **Settings › About phone** (Samsung: **About phone › Software
   information**).
2. Tap **Build number** seven times and enter your PIN.
3. Open **Settings › Developer options** (on some phones, under **System**) and
   switch on **USB debugging**.

### 5. Plug in and allow this Mac

Connect the phone to the Mac with the cable. On the **Allow USB debugging?**
prompt, tick **Always allow from this computer** and tap **Allow**.

If no prompt appears: unlock the phone, try another cable or port, and on
Samsung check that Auto Blocker is off.

### 6. Link the two

1. On the Mac, click **Link** next to your phone. You can also type its address
   or choose **USB**.
2. Check that both screens show the same six-digit code, then confirm on both.

### 7. Finish

- Click **Set up now** (in the setup guide or on Home) while the cable is still
  in: see [View and control your phone](#view-and-control-your-phone).
- Allow the permissions you want from Home › **Optional permissions**, and skip
  the rest.
- Unplug. From now on the two connect over Wi-Fi.

## View and control your phone

<p align="center">
  <img src="docs/images/flow_cable_free.gif" alt="View and control your phone: plug in once, grant, stay trusted, wireless debugging on, unplug, the phone keeps it on and the Mac rejoins" width="90%">
</p>

Plug the phone in with USB once, allow USB debugging, and click **Set up now** on
Home. It:

1. lets McAnLink on the phone switch wireless debugging back on by itself;
2. stops Android forgetting this Mac after 7 days;
3. switches wireless debugging on;
4. reconnects on its own: whenever the phone links to this Mac on Wi-Fi, the
   phone turns wireless debugging on and the Mac joins it.

From then on the phone's screen, apps and camera open inside McAnLink over
Wi-Fi with no share prompts. **Keep wireless debugging on** can be turned off in
Settings › Connection.

## Privacy and security

- Everything stays between your phone and your Mac on your network. There is no
  account and no server.
- The link is TLS 1.3 with both devices' keys pinned. A device can't claim
  someone else's id (the class of bug behind KDE Connect CVE-2025-66270).
- Each feature is a switch on the phone, per feature and per Mac. Each
  permission is optional.
- Wireless debugging accepts only computers you have already allowed over USB,
  and it is encrypted. Treat your Mac's login as the key to the phone while it
  is on.
- The unlock password stays in the Mac's Keychain and is typed only after a
  valid fingerprint signature from the phone.

## What Android or macOS don't allow

- **Call audio on the Mac:** Android doesn't let apps carry call audio over
  Wi-Fi. Bluetooth hands-free from the Mac is not built yet.
- **RCS** messages aren't available to third-party apps; SMS and MMS are.
- **Turning on the hotspot** needs one tap on the phone.
- **The phone as a system webcam** and **phone storage in Finder** need Apple
  developer signing (a Camera Extension and a File Provider).
- **The Play Store build** leaves out SMS, calls and the updater; use the
  direct build for everything.

The full list is in [`docs/roadmap.md`](docs/roadmap.md).

## Build from source

Mac (Command Line Tools are enough; no Xcode project):

```sh
cd mac
swift build
Scripts/test.sh                 # unit tests (Swift Testing)
Scripts/bundle.sh release       # McAnLink.app; copy it to /Applications
```

Android:

```sh
cd android
./gradlew :app:assembleDirectDebug :app:testDirectDebugUnitTest
./gradlew :app:installDirectDebug
```

End to end against a phone or the emulator over USB:

```sh
adb forward tcp:47124 tcp:47123
cd mac && MCANLINK_E2E=1 Scripts/test.sh --filter linkPairAndExercise   # confirm the code on the phone
MCANLINK_E2E=1 MCANLINK_PHONE_ID=<id> Scripts/test.sh --filter EndToEnd
MCANLINK_SCRCPY_TEST=1 Scripts/test.sh --filter ScrcpyStreamTests      # screen and camera over adb
```

Regenerate the README screenshots:

```sh
cd mac && MCANLINK_SHOTS=$PWD/../docs/images Scripts/test.sh --filter readmeShots
```

## Repository layout

| Path | What |
| --- | --- |
| `android/` | Android app: Kotlin, Jetpack Compose. minSdk 29, target 35. Flavors `direct` (everything) and `play`. |
| `mac/` | Mac app: Swift 6, SwiftUI and AppKit, Network.framework, CryptoKit, VideoToolbox, as a Swift package. macOS 14+. |
| `docs/protocol.md` | Connection, trust, pairing and every message type. |
| `docs/roadmap.md` | Feature status by phase. |
| `docs/images/` | README screenshots, diagrams and animations. |
| `proto/mcanlink.proto` | Message schema, documented as protobuf; JSON on the wire. |
| `reports/` | The research behind the design: Link to Windows and Apple Continuity. |

The look is peacock-themed on both devices: midnight and peacock-blue grounds,
teal surfaces, gold hairlines, a feather-eye motif and saffron orange for the
main action. The palette lives in `android/.../ui/Theme.kt` and
`mac/Sources/McAnLink/Theme.swift`.

## License

Copyright (c) 2026 Sriharsha Shesham. All rights reserved; see [LICENSE](LICENSE). The
source is published for reference only. The official builds are free to use,
at home or at work, but not to sell or redistribute. Power mode uses
[scrcpy](https://github.com/Genymobile/scrcpy) (Apache-2.0) and `adb` from your
own Homebrew install; neither is bundled.

Android is a trademark of Google LLC. Mac and macOS are trademarks of Apple Inc.
McAnLink is an independent project, not affiliated with or endorsed by Google
or Apple.
