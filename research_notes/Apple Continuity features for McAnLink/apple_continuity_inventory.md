# Apple Continuity and iPhone-to-Mac integration inventory (as of 29 Nov 2026)

Scope note: iOS 26 / macOS 26 Tahoe are the shipping baseline for late 2025. iOS 27 and macOS 27 were announced at WWDC 2026 (June 2026). macOS 27 is named **"Golden Gate"** and drops Intel Macs ([MacRumors](https://macrumors.com/2026/06/18/three-ways-macos-27-improves-iphone-mirroring); [Digit WWDC26 recap](https://www.digit.in/news/general/wwdc-2026-recap-ios-27-macos-golden-gate-siri-ai-and-everything-apple-announced.html)). It has been in beta and public release since fall 2026. Tags used below: **[SHIPPED]**, **[macOS 27]** (announced at WWDC26 and shipping with the 27 releases), **[RUMOR/WISH]**, and **[UNVERIFIED-BG]**. UNVERIFIED-BG marks background knowledge I did not re-verify this session. The report writer should treat it as lower confidence.

Research budget limit: I used about 16 tool calls. Sections marked UNVERIFIED-BG are where I ran out of budget for primary verification.

## Handoff, Universal Clipboard and the shared Continuity transport

### Takeaway
Handoff and Universal Clipboard run on one transport. Devices on the same Apple Account pair through APNs and send encrypted BLE advertisements of their current activity. Larger payloads go over AWDL/peer-to-peer Wi-Fi with TLS. The user never pairs anything; trust comes from the account and iCloud Keychain. Universal Clipboard items last "briefly", about 2 minutes by community measurement, and Apple publishes no size limit.

### Cited Findings
- **Handoff minimum OS [SHIPPED]:** iOS 8 or later, OS X Yosemite 10.10 or later, all watchOS versions. FaceTime handoff needs iOS 16 / macOS Ventura 13. Hardware: iPhone 5 or later, Mac from 2012 or later (MacBook 2015 or later). — [Apple Continuity system requirements](https://support.apple.com/en-us/108046)
- **Pairing:** When a second device signs in to iCloud, the devices pair over BLE 4.2 "out-of-band using APNs". Each device generates a symmetric 256-bit AES key and stores it in its keychain. — [Apple Platform Security: Handoff](https://support.apple.com/guide/security/handoff-security-secf78dbe639/web)
- **Advertisement crypto:** That key encrypts and authenticates the BLE advertisements that carry the device's current activity, using AES-256-GCM with replay protection. The first time a device sees an advertisement from a new key, it makes a BLE connection to the sender and exchanges the advertisement key. That link uses BLE 4.2 encryption plus per-message encryption, similar to iMessage. APNs is sometimes used instead of BLE. — [Apple Platform Security: Handoff](https://support.apple.com/guide/security/handoff-security-secf78dbe639/web)
- **App-to-web and web-to-app Handoff:** A native app can only take over a web page on domains its developer controls, proven by shared web credentials and validated by the OS. The browser puts the domain in the encrypted advertisement. The receiving app gets only the full URL and page title. A native app can offer a fallback URL that opens in the default browser, with no domain restriction. — [Apple Platform Security: Handoff](https://support.apple.com/guide/security/handoff-security-secf78dbe639/web)
- **Large payloads:** Apps using the larger-data APIs (for example Mail drafts with big attachments) get the first payload over BLE. The receiver then opens a peer-to-peer Wi-Fi connection "similar to AirDrop", TLS-encrypted, with trust from an identity shared through iCloud Keychain. — [Apple Platform Security: Handoff](https://support.apple.com/guide/security/handoff-security-secf78dbe639/web)
- **Universal Clipboard [SHIPPED]:**
  - Minimum OS is iOS 10 / macOS Sierra 10.12. Copying whole files between Macs needs macOS High Sierra 10.13. — [Apple Continuity system requirements](https://support.apple.com/en-us/108046)
  - It uses Handoff and gets the same protection. It is on by default, and developers can opt an app out. Apps can read clipboard data without the user pasting, and Universal Clipboard extends that access to apps on the user's other devices. — [Apple Platform Security: Handoff](https://support.apple.com/guide/security/handoff-security-secf78dbe639/web)
  - Content types are text, images, photos and videos (the steps also mention files). Requirements: devices near each other, same Apple Account, Bluetooth and Wi-Fi on, Handoff on. Lifetime: content stays "briefly", or until something newer is copied on either device. — [Apple: Universal Clipboard](https://support.apple.com/en-us/102430)
  - MacRumors measured the expiry at about 2 minutes at launch (macOS Sierra). Apple has never published a number. — [MacRumors 2016](https://www.macrumors.com/2016/09/20/macos-sierra-universal-clipboard/); [PopSci](https://www.popsci.com/story/diy/copy-paste-across-devices/)
- **macOS 27 change:** WWDC26's list of more than 250 changes has no Universal Clipboard or app-Handoff items. The only Handoff entry is "Pairing and handoff improvements for Made for iPhone hearing devices". — [MacRumors 250-changes list](https://macrumors.com/2026/06/10/apple-lists-250-changes-ios-27-and-more/)

### Inferences
- How Universal Clipboard works: a lazy "promise". The source advertises that it has a clipboard item over BLE, and the payload only moves over AWDL/TLS when the user pastes. An Android companion can copy the pattern: advertise availability, then fetch on paste, with a short TTL of about 2 minutes. On a Mac, that means watching NSPasteboard changeCount and supplying data lazily (NSPasteboardItemDataProvider).
- **[UNVERIFIED-BG]** Developer surface: NSUserActivity (activityType, userInfo, webpageURL, `NSUserActivityTypes` in Info.plist, `continueUserActivity`). Users see an icon at the left/right end of the Dock and in the Cmd-Tab switcher on the Mac, and in the App Switcher on iPhone. Handoff means "same Apple Account and physically near (BLE range)". Third parties cannot plug into Apple's Handoff from Android.
- Universal Clipboard on Mac does not show up as a separate UI; the item simply appears in the Mac pasteboard. A McAnLink version should push straight into NSPasteboard to match it.

### Gaps
- Apple publishes no Universal Clipboard size limit, and I found none measured. The ~2-minute expiry is only a community measurement from 2016, and I did not re-verify it for iOS 26/27.
- I did not re-fetch the current (2025/2026) edition of the Platform Security Guide. The Handoff page I read is dated Feb 2021, but the mechanism is believed unchanged.

## AirDrop and Quick Share-AirDrop interop (Mac-relevant facts)

### Takeaway
AirDrop between iPhone and Mac is shipped and unchanged in model: BLE discovery, then an AWDL transfer. macOS 27 adds "faster AirDrop transfers" and "faster recipient discovery". Since Nov 2025, Google's Quick Share on Pixel 10 can send to and receive from Macs. It expanded to Pixel 9 in Feb 2026, with more OEMs (Nothing, Qualcomm/Snapdragon) in progress. An Android-to-Mac file path therefore already exists natively on some phones.

### Cited Findings
- The AirDrop row on Apple's requirements page lists no OS/hardware minimums and links to per-device guides. — [Apple Continuity system requirements](https://support.apple.com/en-us/108046)
- macOS/iOS 27 list items: "Faster AirDrop transfers", "Faster AirDrop recipient discovery". — [MacRumors 250-changes list](https://macrumors.com/2026/06/10/apple-lists-250-changes-ios-27-and-more/)
- **Pixel 10 launch:** Quick Share-AirDrop interop launched on the Pixel 10 family in Nov 2025 and works with iPhone, iPad **and Mac**. — [MacRumors Nov 2025](https://www.macrumors.com/2025/11/20/iphone-android-airdrop-quickshare/); [BGR: works with Macs and iPads](https://bgr.com/2032430/how-to-use-google-quick-share-airdrop-with-ipad-mac)
- **Pixel 9 and other OEMs:** In Feb 2026 Google expanded it to the Pixel 9 flagships, but not the Pixel 9a. Google's Android engineering VP said it would expand in 2026. Nothing has said it is working on support, and Qualcomm has hinted at Snapdragon support. — [MacRumors Feb 11 2026](https://www.macrumors.com/2026/02/11/airdrop-quick-share-interoperability-more-phones/); [MacRumors Feb 17 2026](https://www.macrumors.com/2026/02/17/android-iphone-airdrop-pixel-9-support/)
- **Pixel 8:** As of June 2026, Pixel 8 and 8 Pro were missing from the supported list. — [9to5Google device list](https://9to5google.com/2026/06/03/android-airdrop-list-of-supported-devices/); [Android Authority](https://androidauthority.com/quick-share-airdrop-pixel-8-pro-omission-3673756/)
- **Pixel 7 Pro / 8 / Pixel Tablet (unverified):** A Sept 2026 report said the feature appeared to be rolling out to these devices; this is not confirmed by Google. — [TuttoAndroid](https://www.tuttoandroid.net/news/2026/09/05/quick-share-airdrop-segnalazioni-pixel-7-8-tablet-1171090/)
- **Distribution:** Google moved the Quick Share extension from a system stub to a Play Store APK, which makes it easier to ship to other OEMs. — [Android Authority / search summary](https://www.androidauthority.com/quick-share-airdrop-functionality-macos-ipad-3618107/)
- Commentary at launch asked whether Apple would block the interop. — [MacRumors](https://www.macrumors.com/2025/11/20/google-iphone-airdrop-surprise/)

### Inferences
- **[UNVERIFIED-BG]** The interop uses AirDrop's "Everyone for 10 minutes" receive mode on the Apple side. The Mac user has to set AirDrop to Everyone (10 min), because the Android phone is not in their contacts or Apple Account. This is not "my own device" trust. McAnLink could add value with persistent, account-paired trust and zero-prompt transfers to the user's own Mac.
- **[UNVERIFIED-BG]** AirDrop itself: BLE advertisements carry short hashes of the sender's contact identifiers, then an AWDL link carries a TLS transfer. Receive modes are Off, Contacts Only, and Everyone for 10 minutes (since iOS 16.2). NameDrop is iPhone-to-iPhone only and does not apply to Mac.

### Gaps
- I did not verify which exact AirDrop receive mode the Pixel interop needs on macOS 26/27.
- I found no official Google device list dated after Sept 2026.

## iPhone Mirroring (macOS 15+), Mac notifications and Live Activities

### Takeaway
iPhone Mirroring is the flagship "beyond Phone Link" feature. It gives full control of a *locked* iPhone from a Mac window: Mac keyboard, trackpad, audio, drag-and-drop of files, and iPhone notifications in the Mac Notification Center. Security comes from a Secure Enclave-pinned identity and keybag unlock over local peer-to-peer wireless. macOS 26 added Live Activities in the menu bar. macOS 27 adds resizable windows/iPad layouts, Control Center (Cmd-4) and DRM video. It is still unavailable in the EU.

### Cited Findings
- **Requirements [SHIPPED]:**
  - macOS Sequoia 15 or later on a Mac with Apple silicon or a T2 chip. iOS 18 or later on an iPhone with a passcode.
  - Same Apple Account with 2FA. Bluetooth and Wi-Fi on.
  - iPhone locked and nearby; it can be charging or in StandBy.
  - The Mac must not be sharing its internet connection or using AirPlay/Sidecar.
  - — [Apple: iPhone Mirroring](https://support.apple.com/en-us/120421); [Apple Continuity system requirements](https://support.apple.com/en-us/108046)
- **Session behaviour:**
  - The session ends when the iPhone is unlocked or the app quits. The iPhone then says it was used from a Mac, and Settings shows which Mac used it and for how long.
  - The session pauses after inactivity.
  - Audio plays through the Mac with Mac-controlled volume, unless headphones are connected to the iPhone. Video plays, but some providers block premium content.
  - The iPhone camera and microphone are unavailable, including for Face ID and calls.
  - — [Apple: iPhone Mirroring](https://support.apple.com/en-us/120421)
- **Notifications:** Once connected, the Mac gets iPhone notifications and Live Activities even when not actively mirroring, as long as the iPhone is on. They can be managed from either device. — [Apple: iPhone Mirroring](https://support.apple.com/en-us/120421)
- **Drag and drop:** Items can be dragged between devices, for example a video from iPhone Photos to the Mac desktop. — [Apple: iPhone Mirroring](https://support.apple.com/en-us/120421)
- **Authentication:** "Ask every time" (Mac password, Touch ID or Apple Watch) or "Authenticate automatically". The automatic option needs the screen-saver password set to Immediately. — [Apple: iPhone Mirroring](https://support.apple.com/en-us/120421)
- **Security model:**
  - The iPhone stays locked, with a persistent Lock Screen notification. A banner appears the first time the iPhone is unlocked after a session.
  - Notification forwarding: devices exchange cryptographic identities over a local peer-to-peer protocol, and the Mac's private key sits in the Secure Enclave. The identity is pinned, so forwarding stops if it changes. Notifications are end-to-end encrypted.
  - Remote unlock uses the same protocol as unlocking an iPhone with Apple Watch, but *secure ranging is not required*. The Mac's Secure Enclave enforces the auth choice. The Mac connects over local wireless peer-to-peer and unlocks the iPhone keybag for the length of the session.
  - — [Apple Platform Security: Auto unlock / iPhone Mirroring](https://support.apple.com/guide/security/automatically-unlock-apple-devices-sec6ab47ebfc/web)
- **EU:**
  - "Currently unavailable in the European Union". EU users can AirPlay the iPhone to the Mac to view it, but not control it. — [Apple: iPhone Mirroring](https://support.apple.com/en-us/120421)
  - Apple cites DMA "regulatory uncertainties" and kept the block in macOS Tahoe. — [MacRumors Jun 2025](https://www.macrumors.com/2025/06/18/apple-on-iphone-mirroring-still-not-in-eu/)
  - Still unavailable as of June 2026 and not expected soon. — [Daring Fireball Jun 2026](https://daringfireball.net/linked/2026/06/16/checking-in-on-the-ios-continental-fun-gap-drift)
  - Availability is reportedly tied to the account's Media & App Store region, not iCloud. — [heise](https://heise.de/-10670669)
- **macOS 26 Tahoe [SHIPPED]:** Live Activities from a nearby iPhone (ride shares, flights, sports scores) appear in the Mac menu bar. Clicking one opens the app in iPhone Mirroring. — [Apple Newsroom macOS Tahoe](https://apple.com/newsroom/2025/06/macos-tahoe-26-makes-the-mac-more-capable-productive-and-intelligent-than-ever); [Apple Continuity system requirements](https://support.apple.com/en-us/108046)
- **macOS 27 [macOS 27]:**
  - Resizable window with multiple aspect ratios, showing a modified iPhone UI or the app's iPad layout. This only works with iOS 27-compatible apps.
  - iPhone Control Center via Cmd-4 or the View menu.
  - DRM-protected video now plays; in Tahoe it showed black.
  - — [MacRumors Jun 2026](https://macrumors.com/2026/06/18/three-ways-macos-27-improves-iphone-mirroring); [MacRumors 250-changes](https://macrumors.com/2026/06/10/apple-lists-250-changes-ios-27-and-more/)
  - Thurrott noted resizing does not yet work in all apps. — [Thurrott](https://www.thurrott.com/?p=337148)
- **iPhone widgets on the Mac desktop [SHIPPED]:** iOS 17 / macOS Sonoma 14. — [Apple Continuity system requirements](https://support.apple.com/en-us/108046)

### Inferences
- These differ from Phone Link: the phone stays locked and private while mirrored, phone audio goes to the Mac, drag-and-drop files work both ways, and mirrored notifications are E2E with a Secure-Enclave-pinned identity. Live Activities appear as menu bar items, and phone widgets run on the Mac desktop. Android analogues for McAnLink: scrcpy-style mirroring, which needs the phone unlocked unless a virtual display is used; NotificationListenerService forwarding; ongoing notifications as menu bar items; and Android app widgets rendered remotely.
- Clicking a notification on the Mac opens that app in iPhone Mirroring. The deep-link-into-mirror pattern is worth copying.

### Gaps
- I found no published numbers for mirroring resolution, frame rate, latency or codec. The "inactivity" auto-pause timeout is not quantified by Apple.

## Calls, Phone app on Mac, Messages/SMS/RCS, FaceTime

### Takeaway
Calls are relayed from the iPhone's cellular line to a Mac on the same network (since Yosemite). macOS 26 adds a full Phone app on the Mac with Recents, Favorites, Voicemail, Call Screening and Hold Assist. SMS/MMS/RCS reach the Mac through Text Message Forwarding or Messages in iCloud. macOS/iOS 27 adds switching between two iPhones on one number and better Messages sync.

### Cited Findings
- **iPhone cellular calls [SHIPPED]:**
  - Needs an iPhone on iOS 8.1 or later with an activated carrier plan, and macOS 10.10 or later. Devices must be on the same network as the iPhone.
  - Mac mini, Mac Studio and Mac Pro need an external mic or headset.
  - FaceTime handoff of a call between devices needs iOS 16 / macOS 13.
  - — [Apple Continuity system requirements](https://support.apple.com/en-us/108046)
- **Phone app on Mac (macOS 26) [SHIPPED]:**
  - Brings Recents, Favorites and Voicemails, plus Call Screening and Hold Assist. Some Apple materials also list Live Translation.
  - Hold Assist waits on hold and rings you when an agent is live.
  - Call Screening answers unknown callers and asks for their name and reason before the Mac rings.
  - — [Apple Newsroom](https://apple.com/newsroom/2025/06/macos-tahoe-26-makes-the-mac-more-capable-productive-and-intelligent-than-ever); [Apple "All New Features macOS Tahoe" PDF](https://www.apple.com/in/os/pdf/All_New_Features_macOS_Tahoe_Sept_2025.pdf); [AppleInsider](https://appleinsider.com/articles/25/06/09/macos-26-tahoe-phone-app-greatly-improves-taking-calls-on-your-mac)
- **Text Message Forwarding [SHIPPED]:** iOS 8 / macOS 10.10. The relaying iPhone needs iOS 8.1 or later and an active carrier plan. — [Apple Continuity system requirements](https://support.apple.com/en-us/108046)
- **RCS:**
  - SMS/MMS/RCS reach the Mac through either Text Message Forwarding or Messages in iCloud. — [Apple Messages for Mac guide](https://support.apple.com/en-ie/guide/messages/welcome-icht66ecaafe/mac); [Apple Discussions](https://discussions.apple.com/thread/256322575)
  - User reports say iOS/macOS 26.5's E2EE RCS broke forwarding to Mac for some users. This is unconfirmed by Apple. — [Apple Discussions](https://discussions.apple.com/thread/256322575)
- **iOS/macOS 27 [macOS 27]:**
  - "Switch between two iPhone devices with the same phone number"
  - "Improved Messages syncing across devices"
  - — [MacRumors 250-changes](https://macrumors.com/2026/06/10/apple-lists-250-changes-ios-27-and-more/)

### Inferences
- **[UNVERIFIED-BG]** Call relay uses the same-Apple-Account identity plus same-LAN reachability, falling back to iCloud/APNs signalling. The Mac shows an incoming-call notification with answer and decline, and you can move an active call between Mac and iPhone. For Android, calls usually go to the Mac over Bluetooth HFP (as Phone Link does) or as an app-level VoIP relay. Call Screening and Hold Assist would have to be built on the phone side (Android has native Call Screen on Pixel).
- RCS on Android is in Google Messages. There is no public API for a third-party Mac client except Google Messages for Web, so RCS parity is hard.

### Gaps
- I did not verify how calls are relayed when the devices are on different networks (Wi-Fi Calling "Calls on Other Devices" through the carrier).

## Continuity Camera, Desk View, Insert from iPhone, Continuity Sketch/Markup

### Takeaway
An iPhone becomes a wireless or wired webcam for the Mac with Center Stage, Desk View, Studio Light and Portrait effects (iOS 16 / macOS 13). "Insert from iPhone" covers taking a photo, scanning documents and adding a sketch directly into Mac apps (macOS 10.14 / 10.15).

### Cited Findings
- **Webcam [SHIPPED]:** iOS 16 / macOS Ventura 13, iPhone XR or later, all Macs. Feature hardware varies; for example Center Stage needs iPhone 11 or later. — [Apple Continuity system requirements](https://support.apple.com/en-us/108046)
- **Insert from iPhone [SHIPPED]:** Photos and document scanning need iOS 12 / macOS Mojave 10.14. Continuity Sketch/Markup needs iOS 13 / macOS Catalina 10.15 and an iPhone 6s or later. — [Apple Continuity system requirements](https://support.apple.com/en-us/108046)

### Inferences
- **[UNVERIFIED-BG]** User experience and API details:
  - The webcam shows up as a system camera (AVCaptureDevice of type continuityCamera) in any Mac app, with automatic switching when the phone is mounted in landscape near the Mac.
  - Desk View uses the Ultra Wide camera to give a top-down desk view; it needs iPhone 11 or later. Studio Light needs iPhone 12 or later.
  - Insert from iPhone is the right-click "Import from iPhone" menu, which puts the camera, scanner or sketch UI on the phone and drops the result at the cursor (NSServicesMenuRequestor).
- **[UNVERIFIED-BG]** For Android on a Mac, a CoreMediaIO Camera Extension is the right Mac-side vehicle to make an Android camera appear as a system webcam.

### Gaps
- I did not fetch the Continuity Camera support page or the developer docs this session, so the Desk View and Studio Light minimum devices are from memory.

## Instant Hotspot and Wi-Fi password sharing

### Takeaway
The Mac sees the user's iPhone hotspot in the Wi-Fi menu without a password, with signal and battery shown (iOS 8.1 / macOS 10.10). iOS 27 makes Personal Hotspot more power-efficient on N1-chip iPhones.

### Cited Findings
- **Instant Hotspot [SHIPPED]:** The hotspot device needs iOS 8.1 or later and an activated carrier plan. The connecting Mac needs macOS 10.10 or later. — [Apple Continuity system requirements](https://support.apple.com/en-us/108046)
- **iOS 27 [macOS 27]:** "More power-efficient Personal Hotspot on N1 devices". — [MacRumors 250-changes](https://macrumors.com/2026/06/10/apple-lists-250-changes-ios-27-and-more/)
- Apple Platform Security has a dedicated "Instant Hotspot security" page, which I did not fetch. — [Apple Platform Security index](https://support.apple.com/guide/security/continuity-security-sec2d3b2bc0b/web)

### Inferences
- **[UNVERIFIED-BG]** How it works: the Mac sends a BLE request. The iPhone turns on its hotspot even if it is off and returns credentials over the encrypted Continuity channel. The Mac Wi-Fi menu lists the phone under "Personal Hotspot" with signal bars, battery and network type (5G/LTE), and you join with no password.
- **[UNVERIFIED-BG]** Wi-Fi password sharing is a prompt on an unlocked iPhone when a nearby contact's device tries to join a network. It is iPhone/Mac to Apple device. Android analogue: Android cannot let a third-party app toggle the tethering hotspot without privileged permissions (there is no public API since Android 8 except LocalOnlyHotspot). This is a known implementation risk for McAnLink.

## Auto Unlock and Approve with Apple Watch, unlocking a Mac with iPhone, Apple Pay, Passwords and passkeys

### Takeaway
An Apple Watch (not an iPhone) can unlock a Mac and approve admin/password prompts. This uses Secure Enclave-to-Secure Enclave STS over BLE, with peer-to-peer Wi-Fi distance bounding (2-3 m or less). There is no shipped "unlock Mac with iPhone". The only iPhone-to-Mac direction is the Mac unlocking the iPhone keybag for Mirroring. Android phones can already act as FIDO hybrid passkey authenticators for a Mac browser by QR code plus BLE.

### Cited Findings
- **Requirements:** Auto Unlock needs watchOS 3 / macOS 10.13 and a Mac from 2013 or later. Approve with Apple Watch needs watchOS 6 / macOS 10.15 for admin password requests. — [Apple Continuity system requirements](https://support.apple.com/en-us/108046)
- **Protocol:**
  - Mutually authenticated Station-to-Station, with long-term keys exchanged on enable and ephemeral keys per request. The tunnel runs Secure Enclave to Secure Enclave; Macs without a Secure Enclave terminate it in the kernel.
  - Same Apple Account with 2FA.
  - Preparation phase: a 32-byte random unlock secret wraps the passcode-derived key.
  - Unlock phase: a new BLE connection, then peer-to-peer Wi-Fi to "securely approximate distance". The secret is released, then rotated.
  - — [Apple Platform Security: Auto unlock](https://support.apple.com/guide/security/automatically-unlock-apple-devices-sec6ab47ebfc/web)
- **Range and conditions:** Watch-to-Mac needs 2-3 m or less. The Mac must have been unlocked another way at least once since the watch went on the wrist. The watch must be unlocked and not in bedtime mode. The same flow approves app requests such as viewing passwords. — [Apple Platform Security: Auto unlock](https://support.apple.com/guide/security/automatically-unlock-apple-devices-sec6ab47ebfc/web)
- **Unlocking a Mac with iPhone:** I found no Apple feature through macOS 27.
  - The macOS 27 Mac User Guide still documents only Apple Watch unlock. — [Apple Mac User Guide](https://support.apple.com/guide/mac-help/mchl4f800a42)
  - Third-party Unlox offers iPhone Face ID/Touch ID unlocking of a Mac over BLE. — [App Store: Unlox](https://apps.apple.com/gb/app/unlox/id1313188193)
  - A Nov 2026 Macworld column only wishes for camera-based unlock on Macs, inspired by a new iOS 27.3 beta iPhone feature. **[RUMOR/WISH]** — [Macworld](https://www.macworld.com/article/3287142/apple-please-bring-that-new-iphone-duo-feature-to-my-macbook.html); [MacStories](https://www.macstories.net/news/apples-latest-second-27-3-developer-beta-adds-face-unlock-for-iphone-duo-new-mac-privacy-controls-and-more/)
- **Apple Pay on Mac:** You pay on the Mac and confirm on a nearby iPhone or Apple Watch. The requirements page lists no OS minimum. — [Apple Continuity system requirements](https://support.apple.com/en-us/108046)
- **Passwords (iOS 27):** "Password help accessible from the Lock Screen". — [MacRumors 250-changes](https://macrumors.com/2026/06/10/apple-lists-250-changes-ios-27-and-more/)
- **FIDO hybrid (formerly caBLE):**
  - The desktop shows a QR code with a `FIDO:/` URI, which the phone scans with the OS camera or Google Lens. The desktop then listens for a BLE advertisement from the phone, and the data flows through a cloud-assisted tunnel. — [Corbado: WebAuthn passkey QR](https://www.corbado.com/blog/webauthn-passkey-qr-code)
  - In July 2026 the FIDO Alliance split the hybrid chapter out as the "Proximity Exchange Protocol" (PXP) Working Draft. — [FIDO PXP WD 2026-07-17](https://fidoalliance.org/specs/hybrid/proximity-exchange-protocol-v1.0-wd-20260717.html); [Corbado on PXP](https://www.corbado.com/blog/proximity-exchange-protocol-pxp)
  - The browser/OS handles discovery and the tunnel; web apps do not call Web Bluetooth. — [Corbado](https://www.corbado.com/blog/webauthn-passkey-qr-code)

### Inferences
- **[UNVERIFIED-BG]** Safari and Chrome on macOS both offer "Use a phone or tablet" for hybrid passkeys, and Android 9+ phones with Google Play Services act as the authenticator. This is the one Apple-grade cross-device auth flow Android already does with Macs natively. McAnLink does not need to rebuild it; at most it can surface it.
- Android-side unlocking of a Mac is feasible as a third-party BLE plus app design (like Unlox or Near Lock). But macOS gives third parties no Apple Watch-style Secure Enclave unlock path. They must use a stored password, an authorization plugin, or accessibility-based approaches, which is a security trade-off to flag.
- **[UNVERIFIED-BG]** iCloud Keychain/Passwords app sync is end-to-end encrypted iCloud sync, not proximity-based. Google Password Manager has no native macOS integration beyond Chrome. McAnLink could cover this with an AutoFill credential provider extension on the Mac (ASCredentialProviderViewController).

### Gaps
- I could not confirm from a primary source that macOS Safari specifically completes hybrid flows with Android phones; it is widely reported but was not re-verified. I did not fetch the Apple Pay security details.

## Sidecar, Universal Control, AirPlay to Mac, Focus, Screen Time, Find My, AirPods switching

### Takeaway
Sidecar and Universal Control are iPad-only; the iPhone has no analogue other than iPhone Mirroring. AirPlay to Mac (macOS 12+) makes the Mac an AirPlay receiver for iPhone video, audio and screen. That is also the EU stand-in for Mirroring. Focus sync, Screen Time and Find My are iCloud-account sync features rather than proximity features.

### Cited Findings
- **Sidecar:** iPadOS 13 / macOS 10.15. macOS 27 adds "Expanded touch support in Sidecar". — [Apple Continuity system requirements](https://support.apple.com/en-us/108046); [MacRumors 250-changes](https://macrumors.com/2026/06/10/apple-lists-250-changes-ios-27-and-more/)
- **Universal Control:** iPadOS 15.4 / macOS 12.4. iPad only; no iPhone entry. — [Apple Continuity system requirements](https://support.apple.com/en-us/108046)
- **AirPlay to Mac:** iOS 14 / macOS Monterey 12. It is the EU fallback for viewing (not controlling) an iPhone on a Mac. — [Apple Continuity system requirements](https://support.apple.com/en-us/108046); [Apple: iPhone Mirroring](https://support.apple.com/en-us/120421)
- **Mutual exclusion:** iPhone Mirroring cannot run while the Mac is using AirPlay or Sidecar or sharing its internet connection. — [Apple: iPhone Mirroring](https://support.apple.com/en-us/120421)

### Inferences
- **[UNVERIFIED-BG]** Not verified this session:
  - Focus sync across devices ("Share Across Devices", iOS 15 / macOS 12, through iCloud).
  - Screen Time across devices (iCloud).
  - Find My on the Mac can locate, ring and lose-mode an iPhone through iCloud; offline finding uses BLE crowdsourcing.
  - AirPods auto-switching between iPhone and Mac (iOS 14 / macOS 11 Big Sur, H1/H2 AirPods, iCloud-paired).
- Android/McAnLink analogues: DND/Focus sync is possible through NotificationManager policy access. Find My is replaceable by Google Find Hub web, but cannot be native. AirPods switching cannot be reproduced; generic Bluetooth multipoint is the closest.

### Gaps
- I did not verify the minimum OS versions for Focus sync, Screen Time and AirPods switching.

## Shortcuts, Safari/iCloud tabs, iCloud Photos, Finder backup, and the proximity UX model

### Takeaway
Apple splits integration into two layers. (1) Account-sync features run through iCloud with no proximity: Safari tabs and Tab Groups, iCloud Photos, Shortcuts sync, Passwords, Messages in iCloud, Focus. (2) Proximity features run over BLE and AWDL among devices on the same Apple Account with 2FA: Handoff, Universal Clipboard, AirDrop, Hotspot, Mirroring, Watch unlock, Continuity Camera. "Nearby" means BLE range for discovery, plus distance bounding of 2-3 m or less for unlock. There is never a manual pairing step.

### Cited Findings
- Proximity features list "devices near each other", same Apple Account, Bluetooth and Wi-Fi on. — [Apple: Universal Clipboard](https://support.apple.com/en-us/102430); [Apple: iPhone Mirroring](https://support.apple.com/en-us/120421)
- Devices pair automatically over BLE out-of-band through APNs once signed into iCloud; there is no user pairing. — [Apple Platform Security: Handoff](https://support.apple.com/guide/security/handoff-security-secf78dbe639/web)
- Unlock-class features add distance bounding of 2-3 m or less. iPhone Mirroring's remote unlock explicitly skips secure ranging. — [Apple Platform Security: Auto unlock](https://support.apple.com/guide/security/automatically-unlock-apple-devices-sec6ab47ebfc/web)
- Phone calls also require "the same network". — [Apple Continuity system requirements](https://support.apple.com/en-us/108046)

### Inferences
- **[UNVERIFIED-BG]** Not verified this session:
  - Safari iCloud Tabs and Tab Groups sync through CloudKit.
  - iCloud Photos is the photo-sync mechanism, with no local Continuity transfer.
  - Shortcuts sync through iCloud. Cross-device actions are limited; for example "Run on" does not exist for iPhone from Mac, although Mac Shortcuts can run synced shortcuts.
  - Finder handles iPhone backup and sync over USB, or over Wi-Fi after you enable "Show this iPhone when on Wi-Fi" (macOS 10.15+, replacing iTunes).
- UX patterns for McAnLink to copy:
  - Pair once by trust (QR or account), then never prompt again.
  - Discover the phone silently over BLE.
  - Escalate to Wi-Fi/peer-to-peer for bulk data.
  - Surface the phone in the menu bar, Dock and Wi-Fi menu rather than in a separate app.
  - Lock the phone while it is remote-controlled, and show the phone owner an audit trail ("used from Mac, duration").

### Gaps
- I did not verify any primary-source minimum OS versions for Shortcuts sync, Safari Tab Groups (believed iOS 15 / macOS 12), or Finder Wi-Fi sync.
- I found no macOS 27 detail on new continuity features beyond the items cited above; coverage says "new continuity features" without specifics. — [Digit WWDC26 recap](https://www.digit.in/news/general/wwdc-2026-recap-ios-27-macos-golden-gate-siri-ai-and-everything-apple-announced.html)
