# Competitor landscape: Android-to-Mac (and Android-to-desktop) companion apps, as of late November 2026

Scope note: research conducted 2026-11-29 via web search and fetches of primary pages (vendor product/support pages, Mac App Store listings, GitHub/KDE repos, tech press). Reddit could not be crawled (the search tool reports reddit.com blocks its user agent), so "Reddit sentiment" is covered only indirectly via Product Hunt, KDE Discuss, Samsung Community and press. Licenses are recorded exactly as stated by the source.

---

## Key Question 1: Does Microsoft Phone Link exist for macOS in any form (2024-2026)? Intel Unison successor?

### Takeaway
No. Phone Link / Link to Windows remains a Windows-only desktop product through late 2026 (Microsoft keeps shipping new Windows 11 integrations in 2025-2026, none for macOS); Intel Unison, the only third-party "Phone Link-like" product with a cross-OEM footprint, was shut down on 30 June 2025 with Intel pointing users to Lenovo Smart Connect (also Windows-only).

### Cited Findings
- Microsoft's 2023 global rollout of Phone Link for iOS explicitly stated support was "not available for iPad (iPadOS) or MacOS at this time"; no later report found reversing this — [TechCrunch](https://techcrunch.com/2023/04/26/imessage-and-more-finally-comes-to-windows-with-global-rollout-of-phone-link-for-ios)
- Wikipedia's Phone Link infobox lists stable releases only for Windows, Android and iOS (Windows release dated September 2026) — [Wikipedia: Phone Link](https://en.wikipedia.org/wiki/Phone_Link)
- Microsoft's official Phone Link help hub covers Windows PCs only — [Microsoft Support: Phone Link](https://support.microsoft.com/en-us/phone-link)
- 2025-2026 Windows-side feature additions: Link to Windows can now lock a Windows 11 PC remotely (but not unlock), gained a "Recent Activity" section (recently received files + clipboard history) and PC-to-phone file sending — [Windows Central](https://www.windowscentral.com/microsoft/windows/your-android-phone-can-now-lock-your-windows-11-pc-but-it-still-cant-unlock-your-computer); [Neowin](https://www.neowin.net/amp/phone-link-now-lets-you-remotely-control-your-windows-11-pc/)
- Microsoft previewed a refreshed Link to Windows Android experience in July 2025 (Windows Insider blog) — [Windows Insider Blog, 24 Jul 2025](https://blogs.windows.com/windows-insider/2025/07/24/previewing-a-refreshed-link-to-windows-experience-for-android-phones/)
- Microsoft is testing a taskbar phone panel, richer Start-menu phone integration, clipboard-history sync and a standalone Messages app (not guaranteed to ship) — [Pureinfotech](https://pureinfotech.com/?p=190019); [Android Authority (standalone Messages app)](https://www.androidauthority.com/microsoft-more-deeply-integrating-android-in-windows-3686649/); [Android Authority, Jul 2026 (phone status flyout with DND/vibrate toggles; no release date)](https://www.androidauthority.com/windows-11-phone-integration-messaging-controls-3724205/)
- A Start-menu phone panel has reached stable Windows 11 builds (Japanese-language report, 2026) — [Lifehacker Japan](https://www.lifehacker.jp/article/2608tried-microsofts-phone-link-again-2026-its-nothing-like-i-remember/)
- Phone Link "app streaming" still only works on supported phones (a Nothing Phone (3) could not use it in testing) — [Beebom](https://gadgets.beebom.com/news/android-phone-windows-11-pc-will-work-much-better-together-report)
- Microsoft began rolling out limited iMessage support in Phone Link on Windows 11 in February 2026 — [iClarified, 6 Feb 2026](https://www.iclarified.com/90330/microsoft-begins-rolling-out-limited-support-for-imessage-on-windows-11)
- Intel Unison end-of-service: "will no longer function correctly or be available for download after June 30, 2025"; Lenovo Aura platforms retained service through 2025 — [Dell KB 000337603](https://www.dell.com/support/kbdoc/en-us/000337603/intel-unison-end-of-service-announcement?lang=en); [Windows Latest, 3 Apr 2025](https://windowslatest.com/2025/04/03/intel-unison-support-ends-on-windows-11-in-june-killing-off-pc-android-ios-bridge-app); [Tom's Hardware](https://www.tomshardware.com/software/intel-discontinues-unison-app-for-connecting-pcs-and-smartphones)
- Intel's support article (last reviewed 5 Jan 2026) directs Unison users to the Lenovo Smart Connect App and says Intel will no longer respond to support inquiries for Unison — [Intel Support article 000102120](https://www.intel.com/content/www/us/en/support/articles/000102120/software.html)
- Lenovo/Motorola Smart Connect supports "iPhones running iOS 15 or later; Windows PCs running Windows 10 or later" (no Mac) — [Lenovo Smart Connect](https://www.lenovo.com/ca/en/software/smart-connect/)
- Dell Mobile Connect (an earlier Phone Link competitor) was discontinued: downloads ended 30 Nov 2022 (US/CA/JP), service ended 31 Jan 2023; other countries 31 Jul 2022 / 30 Nov 2022 — [Dell KB 000199082](https://www.dell.com/support/kbdoc/en-us/000199082)
- Apple's own iPhone Mirroring in macOS Sequoia is the comparison point press uses; TechSpot: Phone Link "will likely never resemble Apple's iPhone screen mirroring in the foreseeable future" — [TechSpot](https://www.techspot.com/news/106561-microsoft-improves-windows-11-iphone-integration-nowhere-near.html)

### Inferences
- Microsoft has had no commercial incentive to ship Phone Link on macOS (it is a Windows 11 differentiator), and the Unison shutdown removed the only vendor-neutral Windows alternative; there is therefore no incumbent "official" Android-on-Mac bridge at all, leaving the field to OEM-specific apps and indie/OSS projects.
- The 2025-2026 Phone Link roadmap (Start-menu panel, clipboard history, Recent Activity, remote lock, PC-to-phone files, standalone Messages app) is a useful "feature parity" checklist for McAnLink.

### Gaps
- No Microsoft statement, leak or roadmap item mentioning macOS was found for 2024-2026 (absence of evidence, not a denial).
- Could not confirm whether File Explorer phone-storage integration or "cross-device resume" shipped in 2026.

---

## Key Question 2: Google's official efforts (Quick Share on Mac, Phone Hub / cross-device services, Messages for web, Android 15/16 "linked devices") and whether any reach macOS

### Takeaway
Google has not shipped a Quick Share app for macOS; instead, since Nov 2025 Pixel 10 (and in 2026 other OEMs) can exchange files with Macs through AirDrop interoperability. Google's rich phone-to-computer stack (Phone Hub, app streaming, cross-device services / "Continue activity") targets ChromeOS/Googlebooks only; the only Google surfaces that work on a Mac are browser-based (Messages for web) or AirDrop interop.

### Cited Findings
- Quick Share-to-Apple: Google added AirDrop interoperability on 20 Nov 2025 "starting with the Pixel 10 lineup"; Pixel 10 can send to iPhones, iPads and macOS devices — [TechCrunch, 20 Nov 2025](https://techcrunch.com/2025/11/20/androids-quick-share-now-works-with-iphones-airdrop-starting-with-the-pixel-10-lineup)
- Mac workflow: set AirDrop to "Everyone for 10 minutes"; Pixel Share > Quick Share > pick the Mac; two-way (Mac can also send to the Pixel). Google said it was built "entirely through its own implementation, with no assistance from Apple"; no separate macOS app mentioned — [Android Authority, 20 Nov 2025](https://www.androidauthority.com/quick-share-airdrop-functionality-macos-ipad-3618107/)
- Expansion in 2026 to Samsung, OPPO, OnePlus, vivo, Xiaomi and HONOR devices — [MacRumors, 2 Jun 2026](https://macrumors.com/2026/06/02/google-airdrop-support-more-android-phones)
- Earlier hints of an Apple-platform Quick Share client were only code strings in Google Play services (Nov 2024), and a Sept 2025 report suggested an online/relay-based version; neither was announced — [9to5Google, 1 Nov 2024](https://9to5google.com/2024/11/01/google-quick-share-macos-ios-hint/); [jetstream.blog, 14 Sep 2025](https://jetstream.blog/2025/09/14/google-quick-share-for-ios-mac-online-feature-expected/)
- Unofficial Mac receivers exist: NearDrop (menu-bar app, "partial implementation of Google's Nearby Share/Quick Share for macOS", Wi-Fi LAN only; QR-code sending added Aug 2025), plus derivatives QuickDrop (Mac App Store) and CrossDrop (Flutter) — [grishka/NearDrop](https://www.github.com/grishka/NearDrop); [Android Authority, Aug 2025](https://www.androidauthority.com/neardrop-adds-qr-code-support-3585455); [QuickDrop on App Store](https://apps.apple.com/do/app/quickdrop-compartir-android/id6740147178?l=en-GB)
- Phone Hub (ChromeOS) features: phone status (signal/battery), quick commands "enable hotspot, silence phone, or locate phone", browse Chrome tabs open on the phone, view/sync notifications, Camera Roll ("Access or download recent photos and screenshots"), "Stream your phone's apps"; requires Chromebook M89+, Android 5.1+, Bluetooth on; app streaming needs same Wi-Fi (or Instant Tethering) and a supported phone: Pixel 4a+ on Android 13+, Nothing Phone (1)/(2), select Xiaomi; limitations: DRM apps may not stream, streams stop on idle, lock screen required — [Google Support: Phone Hub](https://support.google.com/chromebook/answer/10480029)
- App streaming launched May 2023 for Pixel and Xiaomi 12T/13 series; streams start from notifications or the Recent Apps list in Phone Hub — [TechCrunch, 11 May 2023](https://techcrunch.com/2023/05/11/google-enables-chromebook-app-streaming-for-select-pixel-and-xiaomi-devices/amp/); [Chrome Unboxed (Eche)](https://chromeunboxed.com/phone-hub-eche-app-streaming-chromebooks)
- "Cross-device services" (renamed "Multi-Device Services") rolled out July 2024 for Android 11+; a device group enables Call Cast, Wi-Fi Sharing and Hotspot Sharing; groups support up to two phones — [android.com article](https://www.android.com/articles/cross-device-services-and-smartphone-integration/); [Google Support: cross-device services on Googlebook](https://support.google.com/chrome/answer/16945063?hl=en-CA)
- "Continue activity" (hand-off between phone and Googlebook) appeared in Android 17 inside Cross-device services and reached general rollout around mid-Sept 2026 on Pixel 11 — [Android Authority](https://androidauthority.com/android-cross-device-continue-activity-rollout-3711442); [Chrome Unboxed (Android 17 settings hub)](https://chromeunboxed.com/android-17-adds-new-continue-activity-settings-hub-ahead-of-googlebook-launch/)
- Teardowns point to a "Cast trackpad" (phone as mouse for Googlebook) and app streaming to Googlebooks — [Chrome Unboxed](https://chromeunboxed.com/your-android-phone-might-soon-double-as-a-wireless-mouse-for-googlebook/); [TechRadar leak](https://techradar.com/computing/software/leak-suggests-android-and-chromeos-to-receive-deeper-device-integration)
- Android 16 connected-display / desktop windowing: "When a device that supports desktop windowing is connected to an external display, the desktop session is extended across both displays" (tablets/phones, not Chromebooks or Macs) — [Android Developers Blog, Mar 2026](https://android-developers.googleblog.com/2026/03/android-devices-extend-seamlessly-to.html?hl=ru)
- Google Messages for web: pairing is via Google Account sign-in plus an emoji match (QR path de-emphasized; Google: "Don't use QR pairing or you won't be able to get the full experience"); works in Chrome, Firefox, Safari, Edge; requires Android 5.0+; "only one computer can be active at a time"; auto-unpair after "a few weeks" of inactivity; SMS is sent "using a connection from your computer to your phone"; conversations are "encrypted and cached on your browser" — [Google Support: Messages for web](https://support.google.com/messages/answer/7611075?hl=en); [Google Support (account pairing)](https://support.google.com/messages/answer/9363493?hl=en)
- RCS caveats: RCS chats only when all participants have RCS; availability varies by region/carrier — [Google Support RCS](https://support.google.com/messages/answer/9487020?hl=en)
- Account-based pairing allows one active browser instance at a time but permits simultaneous tablet pairing — [Chrome Unboxed](https://chromeunboxed.com/why-google-messages-account-based-pairing-is-a-big-deal/)

### Inferences
- Google's model is "Google account + Google device group"; none of it is exposed as an API a Mac app could join, so McAnLink cannot ride Phone Hub/cross-device services. The AirDrop-interop path and Messages for web are the only Google-blessed Mac touchpoints.
- Phone Hub's exact feature list (status, hotspot, silence, locate, Chrome tabs, notifications, Camera Roll, app streaming) is a well-validated minimum viable feature set for a Mac companion.

### Gaps
- No Google statement about a native macOS Quick Share client was found; the most recent relevant source is June 2026.
- Could not verify whether Messages for web supports full RCS features (reactions, typing indicators) in 2026 from Google's own page.

---

## Key Question 3: Samsung (Flow for Mac, DeX for Mac, Smart Switch, Multi Control)

### Takeaway
Samsung has no Mac phone-companion: DeX for Mac support ended January 2022, Samsung Flow has only ever shipped for Windows (Mac requests on Samsung Community since 2021 remain unanswered), and Multi Control is Galaxy Book / Windows-only; only Smart Switch (one-shot data migration/backup) exists on the Mac App Store.

### Cited Findings
- "Support for Samsung DeX for Mac OS ended as of January 2022"; no updates or support; download removed — [Samsung AU support news](https://www.samsung.com/au/support/newsalert/123379/); [Cult of Mac](https://www.cultofmac.com/758515/samsung-ditching-dex-app-mac/); [SamMobile, 12 Nov 2021](https://www.sammobile.com/news/samsung-dex-shutting-down-windows-7-macos/)
- Phones launched in 2022+ don't support DeX on Mac — [Samsung Community](https://r2.community.samsung.com/t5/Samsung-DeX/DEX-ON-MAC-S-22-ULTRA/td-p/11197537)
- Samsung Flow is a Galaxy phone/tablet + Windows 10/11 companion (Microsoft Store listing; PC unlock dropped "because the Windows policy has changed") — [Microsoft Store: Samsung Flow](https://apps.microsoft.com/store/detail/samsung-flow/9NBLGGH5GB0M); Flow continues to be supported (new icon in One UI 7) — [SamMobile, 27 Dec 2024](https://sammobile.com/news/samsung-flow-app-icon-new-design-one-ui-7-0)
- Mac users have requested Flow since 2021 with no official response; a Feb 2025 post reports only workarounds — [Samsung Community: Flow for macOS](https://r2.community.samsung.com/t5/Galaxy-Store-Apps-more/Samsung-Flow-support-for-MacOS/td-p/8898969); [Samsung Community: Flow and DeX for Mac](https://r2.community.samsung.com/t5/Samsung-DeX/Dex-and-Flow-apps-for-Mac-Os/td-p/19542435)
- Multi Control requires Galaxy Book (2021+) or, since the Sept 2026 Galaxy Connect update, other Windows PCs with Intel/MediaTek/Realtek Bluetooth — [SamMobile, 7 Oct 2026](https://www.sammobile.com/news/samsung-galaxy-multi-control-windows-pc-how-to-use-it/); [Samsung Galaxy Connected Experience](https://www.samsung.com/uk/business/mobile/galaxy-connected-experience/)
- Smart Switch for Mac is on the Mac App Store; Samsung pages list minimum macOS variously as 10.5/10.6/10.9 — [Samsung US: Smart Switch PC or Mac](https://www.samsung.com/us/support/answer/ANS00048603); [Samsung troubleshooting (macOS 10.9+)](https://www.samsung.com/us/support/troubleshoot/TSG10001513/)

### Inferences
- Samsung owners (the largest Android segment) on Macs are entirely unserved by Samsung; this is the biggest addressable audience for McAnLink.

### Gaps
- No Samsung statement explaining the lack of Mac support was found.

---

## Key Question 4: KDE Connect (features, macOS status 2025-2026, protocol, license, other implementations, SMS, Android 10 clipboard)

### Takeaway
KDE Connect is the only mature open protocol for this problem (GPL-2.0/3.0 desktop, fully documented v8 protocol: UDP/mDNS discovery on 1716, TLS over TCP, JSON packets, certificate pinning), but its macOS client remains an unofficial nightly build with recurring reliability/signing issues; several independent GPL implementations exist (GSConnect, Valent, Soduto, KonnectMac), and Android 10+ clipboard restrictions limit phone-to-desktop clipboard sync to a manual "Send clipboard" action.

### Cited Findings
**Features**
- Official feature list: notifications on desktop with reply; control desktop media from phone; phone as remote (mouse/keyboard, presenter); run predefined commands; battery; ring phone; share files/links; browse phone files from desktop (SFTP); control desktop volume — [KDE Community: KDEConnect](https://community.kde.org/KDEConnect)
- 2019 macOS port (GSoC) supported run commands, send/receive SMS, two-way clipboard, notifications — [OMG! Ubuntu, Jul 2019](https://www.omgubuntu.co.uk/2019/07/kde-connect-mac-os-integrate-android); [GSoC 2019 status report](https://community.kde.org/GSoC/2019/StatusReports/WeixuanXiao)

**Protocol (from the official spec)**
- Discovery: "When KDE Connect connects to a new network or at boot, it will broadcast a UDP datagram on port 1716" containing a `kdeconnect.identity` packet (`deviceId`, `protocolVersion`, `tcpPort`); receiver opens TCP to advertised port. mDNS: service `_kdeconnect._udp` with TXT `id` and `protocol` (currently 8). After TCP connect, device A sends identity with `targetDeviceId`/`targetProtocolVersion`; "Device B acts as the TLS client and Device A as the server"; paired devices pin certificates, unpaired accept any (TOFU). Packets: `id` (deprecated, zero), `type` (`kdeconnect.<plugin>[.<action>]`), `body`, optional `payloadSize`/`payloadTransferInfo` (with `port`); "Packets are sent sequentially as strings, separated by a newline character." Pairing v8: `kdeconnect.pair` with `timestamp`; rejected if off by >30 min; verification string = first 8 hex chars of SHA256(both TLS public keys sorted + timestamp). Identity advertises `incomingCapabilities`/`outgoingCapabilities` arrays; `deviceType` in {desktop, laptop, phone, tablet, tv} — [KDE Connect protocol.md](https://invent.kde.org/network/kdeconnect-meta/-/raw/master/protocol.md)
- Packet types (Valent's generated schema reference, protocol v7): battery, clipboard (+clipboard.connect), connectivity_report, contacts (request_all_uids_timestamps / request_vcards_by_uid / responses), findmyphone.request, lock, mousepad (request/echo/keyboardstate), mpris (+request), notification (+action/reply/request), ping, presenter, runcommand (+request), sftp (+request), share.request (+update), sms (messages/request/request_conversation(s)/request_attachment/attachment_file), systemvolume (+request), telephony (+request_mute); pair request times out after 30 s by convention — [Valent protocol reference](https://valent.andyholmes.ca/documentation/protocol.html)

**License**
- kdeconnect-kde: "GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL" — [kde-community mailing list](https://mail.kde.org/pipermail/kde-community/2022q4/007392.html); Wikipedia lists LGPL/GPL — [Wikipedia](https://en.wikipedia.org/wiki/KDE_Connect)
- kdeconnect-ios license file — [lxr.kde.org kdeconnect-ios License.md](https://lxr.kde.org/source/network/kdeconnect-ios/License.md)
- Valent: GPL-3.0-or-later; "only supports features available in the reference implementation" — [linuxphoneapps.org](https://linuxphoneapps.org/apps/ca.andyholmes.valent/); [Valent status discussion](https://github.com/andyholmes/valent/discussions/163)
- GSConnect: "KDE Connect implementation for GNOME", GJS, 3.8k stars; features: share files/links/text, send/receive messages, clipboard, contacts, notifications, media players, system volume, run commands — [GSConnect GitHub](https://github.com/GSConnect/gnome-shell-extension-gsconnect) (license not shown on the page; LICENSES folder exists)
- Soduto: KDE Connect-compatible macOS client mostly in Swift; a KDE bug commenter says Soduto "pairs fine on macos with my android" — [Soduto fork](https://www.github.com/agungrbudiman/Soduto); [KDE Bug 437904](https://bugs.kde.org/show_bug.cgi?id=437904)
- KonnectMac (May 2026): "a native Swift implementation of the KDE Connect protocol (v7) for macOS", Swift/AppKit/SwiftUI, GPL v3, menu-bar app with "zero dependencies", pairs with the official Android app; KDE dev asked "Why not contribute to the official application?" and suggested improving kdeconnect-ios (also native Swift) — [KDE Discuss, 8 May 2026](https://discuss.kde.org/t/konnectmac-a-community-built-native-macos-kde-connect-client/46839); repo https://github.com/aryarajsingh/KonnectMac
- Other Mac client: TURX/kdeconnect-mac — [GitHub](https://github.com/TURX/kdeconnect-mac)

**macOS status**
- KDE's own wiki: KDE Connect "works fairly well on macOS, however there is no official version as of yet"; nightly from Binary Factory; Homebrew cask exists — [KDE Community: KDEConnect](https://community.kde.org/KDEConnect)
- CI builds: macos-arm64 and macos-x86_64 DMGs on cdn.kde.org (master nightlies ~112 MB; release-25.04 branch folders dated 2025-04-22) — [cdn.kde.org macos-arm64](https://cdn.kde.org/ci-builds/network/kdeconnect-kde/master/macos-arm64/); [release-25.04](https://origin.cdn.kde.org/ci-builds/network/kdeconnect-kde/release-25.04)
- Bug 506460 (Jul 2025): request to publish tagged macOS releases or archive master builds because builds are purged when a new one appears — [KDE Bug 506460](https://bugs.kde.org/show_bug.cgi?id=506460)
- Bug 498721 (Jan 2025): user had to override macOS security warning to launch kdeconnect-indicator.app; pairing timed out; menu-bar icon vanished — [KDE Bug 498721](https://bugs.kde.org/show_bug.cgi?id=498721); maintainer Albert Vaca said in Apr 2025 a macOS problem "should be solved now" with a new CI build — [kdeconnect list, Apr 2025](https://mail.kde.org/pipermail/kdeconnect/2025-April/007803.html)
- Bug 473705 (2023): Factory builds didn't work; signing "expects an official MacOS developer identity" — [KDE Bug 473705](https://bugs.kde.org/show_bug.cgi?id=473705); Bug 437904: macOS "do[es] not work reliably unless i kill all kde connect processes" — [KDE Bug 437904](https://bugs.kde.org/show_bug.cgi?id=437904)
- Users report KDE Connect doesn't auto-reconnect on macOS and pairing from Mac to Android times out — [KDE Discuss: no auto reconnect](https://discuss.kde.org/t/kde-connect-doesnt-reconnect-automatically-on-macos/9807); [KDE Discuss: times out](https://discuss.kde.org/t/kde-connect-mac-to-android-times-out/38736/5)
- Wikipedia describes macOS as "available as an unstable nightly build"; a 2026 forum post reports KDE Connect 26.04.2 running on macOS Sequoia with Android app 1.35.9 — [Wikipedia](https://en.wikipedia.org/wiki/KDE_Connect); [KDE Discuss (drawing tablet on macOS)](https://discuss.kde.org/t/does-the-drawing-tablet-digitizer-thing-work-on-macos/48871)
- KDE Connect iOS "is being developed in native frameworks"; full release depends on entitlements "can only be signed by the KDE e.V. development team" — [KDE Community](https://community.kde.org/KDEConnect)

**Android 10 clipboard**
- Android 10+ blocks background clipboard reads; KDE Connect's workaround is a "Send Clipboard" action in its persistent notification / quick-settings tile (one tap after copying); automatic sync requires root (Magisk/Riru whitelist) — [KDE Bug 428167](https://bugs.kde.org/show_bug.cgi?id=428167); [KDE Bug 446366](https://bugs.kde.org/show_bug.cgi?id=446366); [KDE Bug 436329](https://bugs.kde.org/show_bug.cgi?id=436329)
- Bug 492614 (2025) "Automatically send clipboard from android to desktop" was proposed for closing because "there is no easy workaround" — [KDE Bug 492614](https://bugs.kde.org/show_bug.cgi?id=492614); Nov 2023 list thread on a clipboard solution for newer Android — [kdeconnect list, Nov 2023](https://mail.kde.org/pipermail/kdeconnect/2023-November/007745.html)
- Community request to integrate scrcpy into KDE Connect for screen streaming — [KDE Discuss](https://discuss.kde.org/t/integration-with-scrcpy-to-stream-and-interact-with-the-phone/17236)

### Inferences
- The KDE Connect protocol is freely reimplementable (the spec is a document; KonnectMac/Soduto/Valent/GSConnect all did so). A McAnLink client could speak KDE Connect v7/v8 to the existing GPL Android app and inherit a large installed base, while a clean-room Swift/Kotlin implementation keeps McAnLink's own code under any license. Copying code from kdeconnect-kde/android would pull in GPL.
- The recurring macOS pain points (unsigned/unnotarized nightlies, Gatekeeper warnings, no auto-reconnect, menu-bar icon disappearing, Qt look) define the quality bar a native Mac app must beat.
- Desktop-to-phone clipboard works; phone-to-desktop needs a one-tap action, a Share-sheet target, or an accessibility/keyboard-based trick; any Mac companion will hit the same Android limit.

### Gaps
- GSConnect's exact SPDX license was not visible on the fetched page (project is widely described as GPL-2.0; verify in its LICENSES folder).
- Whether current KDE CI macOS builds are Developer-ID signed/notarized could not be confirmed.

---

## Key Question 5: scrcpy (features, architecture, macOS install, latency, license, Mac GUIs, embedding with wireless ADB pairing)

### Takeaway
scrcpy (Apache 2.0) is the de-facto engine for Android mirroring/control without root: it pushes a server jar via ADB, runs it as the `shell` uid, encodes with MediaCodec (H.264/H.265/AV1/VP8/VP9, Opus audio) and decodes in an SDL/FFmpeg client at 35-70 ms latency; since 3.0 it can open a virtual display to stream individual apps. Several Mac GUIs wrap it (Escrcpy, awb, Flutter Scrcpy-GUI, AirSync), and awb demonstrates QR-based wireless-debugging pairing (mDNS + `adb pair`/`adb connect`) in a Rust menu-bar app, which is the realistic path for a Mac app to offer "full control" without root.

### Cited Findings
- Features: mirror "with video and audio, over USB or TCP/IP"; no root, no app on device; Linux/Windows/macOS; audio forwarding (Android 11+), recording, virtual display, mirroring with screen off, two-way copy-paste, camera mirroring (Android 12+), V4L2 webcam (Linux), HID keyboard/mouse simulation (`--keyboard=uhid`), gamepad, OTG mode; performance "30~120fps", quality "1920×1080 or above", latency "35~70ms", startup "~1 second to display the first image"; min Android 5.0 (API 21); USB debugging required (not for OTG) — [scrcpy README](https://github.com/Genymobile/scrcpy/blob/master/README.md)
- License: Apache License 2.0, copyright Genymobile and Romain Vimont — [scrcpy README](https://github.com/Genymobile/scrcpy/blob/master/README.md)
- Architecture (scrcpy 4.0 dev doc): client runs `adb push scrcpy-server /data/local/tmp/scrcpy-server.jar` then `adb shell CLASSPATH=/data/local/tmp/scrcpy-server.jar app_process / com.genymobile.scrcpy.Server 4.0`; "Capturing the screen requires some privileges, which are granted to `shell`"; server fails if client/server versions differ; video via MediaCodec encoding a Surface tied to the display; codecs H.264 (default), H.265, AV1, VP8, VP9; audio via AudioRecord, codecs Opus (default), AAC, FLAC, raw; control socket is bidirectional (input events in, clipboard out) injecting via hidden `InputManager.injectInputEvent()`; control protocol is custom binary; client = SDL (UI/input/threads) + FFmpeg (decode); tunnel default `adb reverse localabstract:scrcpy_<SCID> tcp:27183`, fallback `adb forward`; sockets opened in order video, audio, control; 12-byte frame header (flags, 61-bit PTS, 32-bit size) — [scrcpy doc/develop.md](https://raw.githubusercontent.com/Genymobile/scrcpy/master/doc/develop.md)
- Version history: 3.0 (Nov/Dec 2024) added `--new-display` virtual display and app launch on it, official Linux package — [Ubuntu Handbook](https://ubuntuhandbook.org/index.php/2024/12/scrcpy-3-0-virtual-display-linux-package); [Liliputing](https://liliputing.com/scrcpy-3-0-adds-a-virtual-android-display-to-your-windows-mac-or-linux-pc/); 3.3 (Jun 2025) UHID mouse on virtual displays (Android 15+), Android 16 audio fix — [newreleases.io v3.3](https://newreleases.io/project/github/Genymobile/scrcpy/release/v3.3); 3.3.2 fixed virtual displays broken by a Sept 2025 Pixel security update when desktop-experience features were on — [SourceForge mirror v3.3.2](https://sourceforge.net/projects/scrcpy.mirror/files/v3.3.2); virtual display docs — [Debian sources virtual_display.md](https://sources.debian.org/src/scrcpy/3.3.4-1/doc/virtual_display.md)
- Press positions scrcpy as the Phone Link alternative — [Windows Central](https://www.windowscentral.com/software-apps/scrcpy-phone-link-to-windows-alternative)
- Mac GUIs: Escrcpy (Electron; supports "Pair device using QR code"; macOS/Linux; bundles scrcpy from 1.27.1) — [viarotel-org/escrcpy](https://WWW.GITHUB.COM/viarotel-org/escrcpy); Scrcpy-GUI (Flutter, Windows/macOS/Linux, one-click wireless) — [georgeenglezos/scrcpy-gui](https://awesome.ecosyste.ms/projects/github.com%2Fgeorgeenglezos%2Fscrcpy-gui); scrcpy-plus — [Frontesque/scrcpy-plus](https://github.com/Frontesque/scrcpy-plus); scrcpyui (Swift, 2021) — [blog](https://pedrofraca.github.io/mac/android/swift/2021/02/04/scrcpy-project.html); QtScrcpy and guiscrcpy (PyQt5) are older GUIs — [guiscrcpy FEATURES.md](https://www.github.com/srevinsaju/guiscrcpy/blob/main/docs/FEATURES.md)
- awb ("Android Wifi Bridge for macOS: pair, connect, and mirror Android phones over Wi-Fi"): QR shown on Mac; "awb handles mDNS discovery, `adb pair`, `adb connect`, and reconnects"; manual IP:port fallback; Rust workspace (`awb-core`, CLI, `awb-app` menu-bar); requires adb on PATH, Android 11+; bundles a patched scrcpy on Apple silicon release; MIT license; archived 4 Nov 2026 and succeeded by "Twin, which mirrors iPhones too"; v2.1.0 remains downloadable — [ovitrif/awb](https://github.com/ovitrif/awb)
- AirSync (Mac) uses optional "scrcpy, adb & media-control installed from brew" for mirroring — [sameerasw/airsync-mac](https://github.com/sameerasw/airsync-mac)

### Inferences
- A Mac app can embed `scrcpy-server` (Apache 2.0, attribution only) and either bundle adb or its own ADB-protocol implementation; the user-facing hurdle is enabling Developer Options + Wireless debugging and scanning a pairing QR (Android 11+). awb proves the UX is feasible in a native menu-bar app; its archive status means its MIT code is reusable but unmaintained.
- `--new-display` + `--start-app` gives Phone Link-style per-app streaming windows without any OEM cooperation, which no OEM Mac app offers for non-OEM phones.
- The 3.3.2 breakage shows OS security patches can break virtual-display behaviour; plan for rapid server updates.

### Gaps
- scrcpy README does not state Homebrew instructions (they live in doc/macos.md; `brew install scrcpy` is the documented route per community sources but was not fetched).
- No independent latency benchmarks beyond the README's 35-70 ms claim were found.

---

## Key Question 6: Other commercial/OEM products and which already ship a Mac companion (closest real competitors)

### Takeaway
As of late 2026 the OEMs shipping a true Mac companion are Xiaomi (Xiaomi Interconnectivity, Mac App Store, HyperOS 2/3), OPPO/OnePlus (O+ Connect / OPPO Connect for Mac, 2025) and HONOR (HONOR Connect, formerly WorkStation, Mac App Store since Jul 2025, Magic V5/MagicPad3 only); Samsung, Motorola/Lenovo, Huawei and vivo remain Windows-only, and Nothing's Warp (Chrome-extension, Google-Drive-relayed) was pulled hours after its April 2026 launch. Cross-OEM commercial options on Mac are AirDroid, Pushbullet, Join, Vysor, ApowerMirror and a wave of 2025-2026 indie Mac apps (Bounce Connect, AirSync, Sidekick, Droid2PC, Synqed).

### Cited Findings
**Xiaomi**
- Xiaomi Interconnectivity (Mac App Store id6673908449, free, Beijing Xiaomi Co., Ltd; macOS 12.0+; 4.6/5 from 721 ratings; v3.2.0 Nov 13): "designed for Apple devices" for cross-device collaboration: file transfer, data sync, screen sharing; notification sync, reply to messages from Xiaomi apps, share images/files, one-tap hotspot, device finding, Xiaomi Cloud Album, Mi Share outside LAN, Touch to Share (Wi-Fi/contacts/web pages), Home screen+ on iPad; requires HyperOS 2, Device Interconnectivity Services 16.00.50+, Xiaomi Share 3.3.0+ — [Mac App Store listing](https://apps.apple.com/us/app/xiaomi-interconnectivity/id6673908449)
- HyperOS 3 (Nov 2025) ties Xiaomi phones to Mac: requires macOS 12+, Xiaomi Interconnectivity 2.0.0+, Bluetooth on, same Wi-Fi and same Xiaomi account; "Device interconnection" and "Home screen+" enabled on phone — [Ubergizmo, 28 Nov 2025](https://www.ubergizmo.com/2025/11/hyperos-3-links-xiaomi-apple)
- German review: Mac-to-phone sending via right-click Share menu didn't work (must select files inside the app); third-party store reviews cite frequent disconnections, lag, bugs in calls and clipboard — [smartzone.de review](https://www.smartzone.de/xiaomi-hyperconnect-test/); [mwm.ai listing](https://mwm.ai/ja/apps/xiaomi-interconnectivity/6673908449)

**OPPO / OnePlus**
- O+ Connect for Mac launched with the Oppo Find N5 (21 Feb 2025): remote file management (copy/paste/delete/move, view/edit without copying), file sharing ("100 photos... in a mere 8 seconds"), Find N5 screen as external monitor for the Mac (folded: top half macOS, bottom half touchpad/keyboard); "currently available for the Oppo Find N5 model only" at launch — [GadgetByte Nepal, 21 Feb 2025](https://www.gadgetbytenepal.com/oppo-o-plus-connect/); Find N5 "Remote to Mac" — [Coolsmartphone, 16 Mar 2025](https://www.coolsmartphone.com/2025/03/16/remote-to-mac-on-oppo-find-n5/)
- OnePlus 13R gained Mac interoperability via O+ Connect — [TechRadar NL](https://global.techradar.com/nl-nl/phones/oneplus-phones/oneplus-13r-werkt-nu-beter-samen-met-macbooks); UK availability of AirDrop-style sharing — [TechRadar UK](https://www.techradar.com/phones/oneplus-phones/no-iphone-no-problem-the-o-connect-app-from-oneplus-gives-uk-users-airdrop-style-file-sharing)
- Setup: same Wi-Fi + Bluetooth; drag files onto the Mac app; feature set varies by model/region (file browsing, casting, clipboard/notification sync, keyboard-mouse sharing, remote control); naming inconsistency: download site says "OPPO Connect", OnePlus docs say "O+ Connect"; macOS requirement conflicting (10.14+ in OnePlus docs vs 15.0+ in a store listing) — [TechPP, 29 Oct 2025](https://techpp.com/2025/10/29/how-to-connect-oneplus-phone-to-a-mac-using-o-connect/) (page returned 403 on direct fetch; details from search snippet)

**HONOR**
- "HonorConnect-HonorWorkStation" (Mac App Store id6742048745, free, Honor Device Co., Ltd; macOS 12.0+; 263.9 MB; v1.0 on 18 Jul 2025, v1.0.1633 on 19 Nov [2026] renamed WorkStation -> HONOR Connect): "a one-stop office center, offers global connectivity and integrated office services for Mac users"; phone screen mirroring on Mac, HONOR Notes sync, file transfer without mobile data, one-click hotspot (MagicOS 11.0+), Device center (sharing, casting, Connected Files), notification forwarding, phone/foldable as extended display — [Mac App Store listing](https://apps.apple.com/us/app/id6742048745)
- Mac interconnection "currently supported only on the Magic V5 and MagicPad3, with other models to follow" — [HONOR Connect page](https://www.honor.com/uk/tech/connect/)

**Motorola / Lenovo**
- Smart Connect PC component is Windows 10/11 (Microsoft Store); supported computers: "iPhones running iOS 15 or later; Windows PCs running Windows 10 or later"; MWC 2025 AI update was Windows/Android-focused — [Lenovo Smart Connect](https://www.lenovo.com/ca/en/software/smart-connect/); [9to5Google, 2 Mar 2025](https://9to5google.com/2025/03/02/smart-connect-android-motorola-lenovo/); [Android Central](https://www.androidcentral.com/apps-software/motorola-smart-connect-gains-new-ai-features-via-new-update)

**Huawei**
- PC Manager is Windows (latest 14.0.7.260); Mac access to Huawei Share files is via Finder > Network (SMB) and limited to "macOS 10.8 to 10.14" — [Huawei PC Manager](https://consumer.huawei.com/en/support/pc-manager/); [Huawei Share support](https://consumer.huawei.com/en/support/content/en-us15870902/)

**vivo**
- vivo Office Kit App Store listing is iPhone/iPad (id6748333034); Android side on OriginOS 6 via APK; desktop suite listed as Windows on SourceForge; a Chinese download site claims a Mac build (unverified) — [App Store: vivo Office Kit](https://apps.apple.com/us/app/-/id6748333034); [APKMirror](https://apkmirror.com/apk/vivoglobal/quantum-kit/vivo-office-kit-5-0-0-15-release); [SourceForge](https://sourceforge.net/app/vivo/)

**Nothing**
- Nothing Warp (15 Apr 2026): Android app + "Nothing Warp" Chrome extension; sign in with same account; files routed via Google Drive as a "temporary bridge"; any Android phone; "Mac, Windows, and Linux" via Chrome; removed from Play Store and Chrome Web Store hours after launch, no explanation — [Android Central, 15-16 Apr 2026](https://www.androidcentral.com/phones/nothing-phones/nothing-launches-warp-to-share-files-between-android-and-macos); [Android Authority](https://www.androidauthority.com/nothing-warp-3657717/)

**Cross-OEM commercial**
- AirDroid Personal: $3.99/month or $29.99/year ($2.50/mo); free tier 2 Android devices and 30 MB remote file limit; paid 3 Android devices, 1 GB per remote file, up to ten devices — [AirDroid pricing](https://www.airdroid.com/pricing/airdroid-personal/)
- AirDroid Cast: free same-WLAN casting; paid ~$2.49/mo "Remote Casting" ($19.99/yr) and $3.49/mo "Cast & Control" ($29.99/yr) per third-party listings (dates uncertain) — [AirDroid Cast pricing](https://www.airdroid.com/ja/pricing/airdroid-cast/?lang=en); [SaaSworthy](https://www.saasworthy.com/product/airdroid-cast/pricing)
- Pushbullet Pro: launched Nov 2015 at $4.99/mo or $39.99/yr, moving previously-free features (universal copy/paste, mirrored notification actions, unlimited SMS) behind the paywall; adds 100 GB storage, 1 GB files; same $39.99/yr / $4.99/mo quoted in a 2025 copy of an Android Authority article — [Engadget, 17 Nov 2015](https://www.engadget.com/2015/11/17/pushbullets-pro-syncing-service-is-stuff-that-used-to-be-free/); [VentureBeat](https://venturebeat.com/ai/pushbullet-launches-5month-premium-plan-and-will-now-charge-to-use-some-existing-free-features); [Android Authority mirror, 2025](https://sqqovari.pages.dev/posts/pushbullet-pro-offers-premium-features-and-100gb-of-storage-for-39-99-a-year)
- Join by joaoapps: clipboard sync, SMS notifications and sending, per-app notification sync, link sharing; "Desktop app for Windows, Mac or Linux", Chrome extension, Windows Store app, web; integrations Tasker, IFTTT, Node-RED, MQTT, Google Assistant, API — [joaoapps.com/join](https://joaoapps.com/join/)
- Vysor: Free (mirror/control, screenshots, keyboard/mouse); Pro $2.50/month, $10/year or $40 lifetime: high-quality mirroring, fullscreen, wireless, drag-and-drop files, audio mirroring, recording, desktop notifications (Android), multiple displays, "AI automation via MCP"; Windows/macOS/Linux/ChromeOS/web; mirrors iPhone and Android — [vysor.io](https://www.vysor.io/)
- ApowerMirror: free tier; listings show ~$29.95 per user per month and business licence $79.95/yr (inconsistent) — [Capterra](https://www.capterra.com/p/202453/ApowerMirror/)
- MacDroid: Wi-Fi, ADB ("Advanced mode") and MTP modes; mounts Android in Finder; macOS 11.5+; free = Android-to-Mac only, Pro = both directions (~$20/yr per a user review) — [macdroid.app](https://www.macdroid.app/)
- OpenMTP: MIT, Ganesh Rathinavel, ~3.6k stars, 112 open issues; last push 2024-07-04 per ecosyste.ms; Homebrew cask; v2.0.0-beta.1 — [ganeshrvel/OpenMTP](https://github.com/ganeshrvel/OpenMTP); [ecosyste.ms](https://awesome.ecosyste.ms/projects/github.com%2Fganeshrvel%2Fopenmtp)
- Android File Transfer for Mac discontinued (one guide says May 2024); Apple Discussions thread confirms it is no longer downloadable — [Apple Discussions](https://discussions.apple.com/thread/256100333); [Eltima guide](https://mac.eltima.com/android-file-transfer-alternative.html)

**Indie Mac-native competitors (2025-2026)**
- Bounce Connect (launched 2026, $10.99 one-time, "Fully local. Encrypted. No cloud.", "Built natively for macOS"): SMS reply incl. dual-SIM, view/make/answer/mute calls incl. WhatsApp (but "you can't talk directly through the Mac" due to "Android system limitations around call audio access"), notification dismissal sync, resumable file transfer (~800-900 Mbps claimed on Wi-Fi 6), universal clipboard, Smart Wi-Fi Lock — [Product Hunt: Bounce Connect](https://www.producthunt.com/posts/bounce-connect)
- AirSync (sameerasw): Mac app Swift/SwiftUI, "Bring the forbidden macOS continuity to Android", min macOS 14.5, 894 stars, Share-menu extension sends files to Android via Quick Share transfer; uses QRCode, Swifter (HTTP/WebSocket), Sparkle, media-control, LottieUI; LICENSE plus a COMMERCIAL-EULA.txt (dual licensing); Android app forwards notifications, described as MIT on search pages — [sameerasw/airsync-mac](https://github.com/sameerasw/airsync-mac); [AlternativeTo (MIT/freemium)](https://alternativeto.net/software/airsyncmac/about/)
- Sidekick (solo dev "Chetan"): free beta; Android 10+ to Apple-silicon Mac (macOS 11+) over own Wi-Fi or phone hotspot; "without any cloud server"; features chosen by user votes — [Product Hunt: Sidekick](https://www.producthunt.com/products/sidekick-18?launch=sidekick-30)
- Droid2PC (Apr 2026): notifications, calls/SMS "where supported", file/photo access, screen mirroring, clipboard; local Wi-Fi first, "remote P2P-style connectivity over the internet", relay "may still be involved"; Android + macOS focus, also Microsoft Store — [DEV Community (first-party)](https://dev.to/droid2pc/why-android-and-mac-still-feel-disconnected-and-what-we-built-instead-with-droid2pc-1d72)
- Synqed - "SMS & Calls on Mac" (Play Store) — [Google Play](https://play.google.com/store/apps/details?id=studio.synqed)
- Sefirah (GPL-3.0, Kotlin Android + Windows desktop) explicitly does not support Mac — [Product Hunt: Sefirah](https://www.producthunt.com/posts/sefirah); [shrimqy/Sefirah-Android](https://github.com/shrimqy/Sefirah-Android)
- LocalSend is the top-rated free/open-source "Phone Link alternative" on AlternativeTo (file transfer only) — [AlternativeTo: Phone Link alternatives](https://alternativeto.net/software/your-phone/)
- Beeper: Google Messages connection replaced the old Android SMS bridge (needs Android with SIM; Google Messages must remain default SMS app; RCS + SMS); iMessage connection only via Beeper on a Mac — [Beeper help: Google Messages](https://help.beeper.com/chat-networks/google-messages-getting-started-guide); [9to5Google, Feb 2025](https://9to5google.com/2025/02/25/beeper-desktop-ios-new-apps-beta/)

### Inferences
- OEM Mac apps (Xiaomi, OPPO/OnePlus, HONOR) are free, account-gated, locked to recent flagship/HyperOS/MagicOS versions, and reviews highlight flakiness; none serves Pixel, Samsung, Motorola or older phones. The vendor-neutral, local-first niche on Mac is only occupied by small indie apps and the fragile KDE Connect nightly.
- Pricing anchors for the category on Mac: $10.99 one-time (Bounce Connect), $10/yr or $40 lifetime (Vysor Pro), $29.99/yr (AirDroid), $39.99/yr (Pushbullet Pro). Users pay for wireless mirroring, two-way file transfer, larger files and notification actions.
- Nothing Warp's and Google's rumored Quick Share-for-Apple approach both lean on cloud relays; indie Mac apps market "no cloud" as a selling point, suggesting local-first E2E is a differentiator.
- Call audio over the Mac is the hard wall every indie hits (Android restricts call-audio capture); OEM apps achieve it via privileged system services.

### Gaps
- Official O+ Connect Mac App Store listing could not be identified (the id6757081472 listing is an unrelated "O-Connect" meeting app).
- Pushbullet's current official pricing page failed to load; Join's price (historically a one-time purchase) was not visible on the fetched page.
- vivo Office Kit for Mac: no official vivo source found; Huawei: no Mac PC Manager found.
- Motorola Smart Connect: no Mac support found (negative result; Lenovo page lists only iPhone/Windows).

---

## Key Question 7: Reusable building blocks (mDNS, WebSocket, serialization, WebRTC, codecs, crypto, KMP/Compose vs SwiftUI)

### Takeaway
Permissively licensed pieces exist for almost every layer (scrcpy-server Apache 2.0; awb MIT Rust pairing flow; NearDrop/QuickDrop Quick Share receiver code; GetStream WebRTC builds for Android and macOS; libsodium via lazysodium), while the KDE Connect protocol spec is freely implementable; Kotlin Multiplatform is production-ready for a shared core but Swift Export is still Alpha (Beta on the roadmap) and Compose Multiplatform 1.10 is stable on desktop, so a KMP core with Objective-C interop or a native SwiftUI shell remain the pragmatic choices in late 2026.

### Cited Findings
- scrcpy-server/client: Apache 2.0 (see KQ5) — [scrcpy README](https://github.com/Genymobile/scrcpy/blob/master/README.md)
- awb: MIT Rust implementation of QR-driven wireless-debugging pairing (mDNS discovery, `adb pair`, `adb connect`, reconnect), archived Nov 2026 — [ovitrif/awb](https://github.com/ovitrif/awb)
- KDE Connect protocol spec (v8) is a public document; mDNS service `_kdeconnect._udp`, UDP 1716, TLS, JSON newline-delimited packets — [protocol.md](https://invent.kde.org/network/kdeconnect-meta/-/raw/master/protocol.md); Valent's JSON schemas document each packet body — [Valent protocol reference](https://valent.andyholmes.ca/documentation/protocol.html)
- NearDrop publishes its own Quick Share protocol documentation in the repo; derivatives CrossDrop and QuickDrop build on it — [grishka/NearDrop](https://www.github.com/grishka/NearDrop); [CrossDrop](https://github.com/medformatik/crossdrop)
- WebRTC: GetStream's StreamWebRTC Swift package builds for macOS arm64 (reference 156.0.4, min macOS 11.0) — [Swift Package Index build log](https://swiftpackageindex.com/builds/D5354FC6-ED9C-4278-AF33-85DB69DB1D31)
- libsodium bindings: lazysodium-android (terl; Maven `com.goterl:lazysodium-android` 5.2.0; a blob-free fork by MuntashirAkon at 4.3.0; a 2025 fork rebuilt .so files with NDK 29 on 22 Oct 2025) — [terl/lazysodium-android](https://github.com/terl/lazysodium-android?ref=androidweekly.io); [Maven Central](https://central.sonatype.com/artifact/com.goterl/lazysodium-android); [MuntashirAkon fork](https://github.com/MuntashirAkon/lazysodium-android); [copelandsoftware fork](https://gh.r-mj.com/copelandsoftware/lazysodium-android)
- Kotlin Swift Export: "currently in Alpha"; Kotlin 2.4.0 (June 2026) added async support (suspend -> Swift `async`, Flow -> `AsyncSequence`); roadmap item "Swift Export: from Alpha to Beta"; Aug 2025 roadmap had aimed for a stable release in 2026 — [Kotlin docs: Swift export](https://kotlinlang.org/docs/native-swift-export.html); [Kotlin roadmap](https://kotlinlang.org/docs/roadmap.html); [KMP roadmap Aug 2025](https://blog.jetbrains.com/kotlin/2025/08/kmp-roadmap-aug-2025/)
- JetBrains discontinued Swift-language IDE support in the KMP plugin (Oct 2026) but "Swift Export and importing Swift packages into Kotlin projects, is not affected" — [JetBrains blog, Oct 2026](https://blog.jetbrains.com/kotlin/2026/10/discontinuing-swift-language-ide-support-in-the-kotlin-multiplatform-plugin/)
- Compose Multiplatform 1.10.0 released (stable) Jan 2026 with common `@Preview`, Navigation 3, Compose Hot Reload stable and on by default for desktop; 1.10.1 patch Feb 2026; 1.11 in alpha (known macOS issue: SwingPanel not rendering); 1.11 minimum macOS 13 arm64 — [JetBrains blog, Jan 2026](https://blog.jetbrains.com/kotlin/2026/01/compose-multiplatform-1-10-0/); [changelog mirror](https://gitcode.com/GitHub_Trending/co/compose-multiplatform/blob/9fd1a5c28934a02a073bfddfc6b5a22c6f2ad465/CHANGELOG.md); [compatibility page](https://kotlinlang.org/docs/multiplatform/compose-compatibility-and-versioning.html)
- Compose for Desktop renders via Metal on macOS — [JetBrains Milestone 4 post](https://blog.jetbrains.com/?p=148233/); third-party macOS-styled component library compose-macos-ui released Aug 2026 — [NucleusFramework](https://github.com/NucleusFramework/compose-macos-26-ui/wiki)
- Precedent for native-Swift KDE Connect clients: KonnectMac (GPL v3, Swift/AppKit/SwiftUI), Soduto (Swift), kdeconnect-ios (native frameworks) — [KDE Discuss](https://discuss.kde.org/t/konnectmac-a-community-built-native-macos-kde-connect-client/46839); [KDE Community](https://community.kde.org/KDEConnect)
- Indie Mac apps use plain Swift/SwiftUI with lightweight HTTP/WebSocket servers (AirSync uses Swifter) — [sameerasw/airsync-mac](https://github.com/sameerasw/airsync-mac)

### Inferences
- License map for reuse: Apache 2.0 (scrcpy) and MIT (awb, OpenMTP, NearDrop derivatives, AirSync Android) can be embedded in a permissively licensed McAnLink; anything from kdeconnect-kde/android, GSConnect, Valent, KonnectMac or Sefirah is GPL and would make McAnLink GPL if code is copied; reimplementing the KDE Connect protocol from the spec avoids that.
- Given Swift Export is Alpha, a KMP shared core would be consumed from Swift via the mature Objective-C header export; Compose Multiplatform desktop is stable but produces a JVM app that doesn't look native, which is the exact complaint KonnectMac's author raised against Qt KDE Connect ("wanted something pretty"). A native SwiftUI menu-bar shell plus a Kotlin (Android) / Swift (Mac) protocol implementation sharing a schema (JSON/Protobuf/CBOR) is the pattern every successful Mac indie uses.

### Gaps
- No search results were obtained for stream-webrtc-android, Ktor/OkHttp WebSocket on macOS, Protobuf/CBOR Kotlin libraries, Opus bindings or a Noise-protocol Kotlin library (query budget); these are well-known libraries but not verified here.
- Android NsdManager/jmDNS mDNS reliability on Android was not researched.

---

## Key Question 8: Business models, what users pay for, and Mac-user sentiment (App Store reviews, forums)

### Takeaway
Paid features that convert across the category are wireless/remote connectivity, two-way and large file transfer, notification actions and screen mirroring quality, at price points from a $10.99 one-time purchase to ~$30-40/year; Mac users' sentiment (forums, Product Hunt, KDE Discuss, Samsung Community) consistently frames the problem as "Continuity covers iPhone, Phone Link covers Windows, Android+Mac has nothing", with recurring complaints about OEM lock-in, cloud routing, CLI/USB setup and flaky reconnects.

### Cited Findings
- Price points: AirDroid Personal $3.99/mo or $29.99/yr; paid unlocks 1 GB remote files vs 30 MB free and more devices — [AirDroid pricing](https://www.airdroid.com/pricing/airdroid-personal/); Pushbullet Pro $4.99/mo or $39.99/yr for universal copy/paste, notification actions, unlimited SMS, 1 GB files, 100 GB storage — [Engadget](https://www.engadget.com/2015/11/17/pushbullets-pro-syncing-service-is-stuff-that-used-to-be-free/); Vysor Pro $2.50/mo, $10/yr, $40 lifetime for wireless, HQ mirroring, drag-drop files, audio — [vysor.io](https://www.vysor.io/); Bounce Connect $10.99 one-time — [Product Hunt](https://www.producthunt.com/posts/bounce-connect); MacDroid Pro ~ $20/yr for two-way transfer (user review) — [macdroid.app](https://www.macdroid.app/)
- Pushbullet's 2015 paywalling of formerly-free features generated backlash ("stuff that used to be free") — [Engadget](https://www.engadget.com/2015/11/17/pushbullets-pro-syncing-service-is-stuff-that-used-to-be-free/); [SlashGear](https://www.slashgear.com/pushbullet-pins-price-to-formerly-free-features-17414834)
- OEM Mac apps are free but account-gated; Xiaomi Interconnectivity rates 4.6/5 (721 ratings) on the US Mac App Store while third-party review aggregations cite disconnections, lag and clipboard/call bugs — [Mac App Store](https://apps.apple.com/us/app/xiaomi-interconnectivity/id6673908449); [mwm.ai](https://mwm.ai/ja/apps/xiaomi-interconnectivity/6673908449)
- HONOR Connect for Mac has too few ratings to display a score 16 months after launch — [Mac App Store](https://apps.apple.com/us/app/id6742048745)
- Sentiment framing: Sidekick launch page says Continuity covers iPhone and Phone Link covers Windows, leaving Android-on-Mac users without a bridge — [Product Hunt: Sidekick](https://www.producthunt.com/products/sidekick-18?launch=sidekick-30); Samsung Community answer: Apple's ecosystem apps are built around iPhone and Android users on Macs are left out — [Samsung Community](https://us.community.samsung.com:443/t5/Samsung-Apps-and-Services/Having-an-App-similar-to-Link-to-Windows-but-for-Apple-Mac/td-p/2574537); Product Hunt discussion "If you use an Android phone with a Mac, how do you move files between them?" — [Product Hunt / Vianta Connect](https://www.producthunt.com/p/vianta-connect/if-you-use-an-android-phone-with-a-mac-how-do-you-move-files-between-them)
- Droid2PC's (first-party) summary of pain points: interruptions for 2FA codes/work messages/delivery alerts; getting a photo to the computer means messaging yourself, cloud upload or a cable; existing tools are split (good at mirroring but weak at files; route traffic through own infrastructure; assume comfort with CLI, manual setup or USB) — [DEV Community](https://dev.to/droid2pc/why-android-and-mac-still-feel-disconnected-and-what-we-built-instead-with-droid2pc-1d72)
- "Phone Link is Windows-only, KDE Connect assumes a Linux desktop, and AirDrop assumes you bought an iPhone" — [Product Hunt (Vianta Connect thread)](https://www.producthunt.com/p/vianta-connect/if-you-use-an-android-phone-with-a-mac-how-do-you-move-files-between-them)
- Droid-Life editorial: "Google, Please Release a Quick Share App for macOS" — [Droid-Life](https://www.droid-life.com/?p=305049)
- Press covering indie Mac/Android apps: "This app makes it easy for Androids and Macs to..." (AirSync) — [Yahoo Tech](https://tech.yahoo.com/apps/articles/app-makes-easy-androids-macs-143000870.html); Cult of Mac on a Mac app for Continuity-like Android features — [Cult of Mac](https://www.cultofmac.com/news/mac-app-enjoy-continuity-android-devices)
- KDE Connect macOS complaints: Gatekeeper override needed, pairing timeouts, vanished menu-bar icon, no auto-reconnect, need to kill processes — [Bug 498721](https://bugs.kde.org/show_bug.cgi?id=498721); [KDE Discuss](https://discuss.kde.org/t/kde-connect-doesnt-reconnect-automatically-on-macos/9807); [Bug 437904](https://bugs.kde.org/show_bug.cgi?id=437904)
- Hacker News: a commenter recommends KDE Connect for phone-laptop integration ("It works great between my phone and laptop") — [HN comment thread](https://news.ycombinator.com/threads?id=emmaexe)
- A 2026 "This Free Windows App is Better Than Phone Link in Every Way" piece on Sefirah shows demand for local-first open alternatives (Windows) — [ProPakistani, 17 Aug 2026](https://propakistani.pk/2026/08/17/this-free-windows-app-is-better-than-phone-link-in-every-way/)

### Inferences
- A one-time purchase or modest yearly fee for "pro" features (mirroring, large/two-way transfer, call/SMS handling) is accepted; the free tier must include basic notifications and clipboard to avoid Pushbullet-style backlash.
- Native Mac look-and-feel, signed/notarized builds, reliable auto-reconnect and no-account/no-cloud operation are the differentiators users repeatedly ask for and that OEM apps and KDE Connect fail on.

### Gaps
- Reddit threads (r/MacOS, r/Android) could not be fetched: the search tool reports reddit.com blocks its crawler. Sentiment above is from Product Hunt, KDE Discuss, Samsung Community and press only.
- No Mac App Store review text for Xiaomi Interconnectivity or HONOR Connect was retrievable beyond aggregate rating counts.
