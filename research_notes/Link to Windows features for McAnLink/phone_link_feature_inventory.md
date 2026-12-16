# Microsoft Phone Link / Link to Windows: complete user-facing feature inventory (state as of late November 2026)

Scope: Windows-side **Phone Link** (formerly "Your Phone", renamed March 2022), Android-side **Link to Windows** (package `com.microsoft.appmanager`, formerly "Your Phone Companion"), the Windows 11 system component **Cross Device Experience Host** (CDEH), and the Windows 11 shell integrations (Settings > Mobile devices, File Explorer phone node, Start menu companion panel, taskbar Resume badges). The iPhone subset is covered briefly at the end.

Research date: 2026-11-29. Latest shipped versions found: Phone Link (Windows) 1.26102.181.0 dated 2026-11-24 per TechSpot's download listing; Wikipedia lists "October 2026 Update (1.26101.118)" dated 2026-11-18, Android Link to Windows 1.25102.140, iOS 1.26102.58 — [TechSpot](https://www.techspot.com/downloads/3660-phone-link-app.html); [Wikipedia](https://en.wikipedia.org/wiki/Phone_Link). Microsoft publishes no consolidated changelog; its "What's new" page is stale (only covers the 2022 rebrand) — [Microsoft Support: What's new](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/what-s-new-and-announcements-for-the-phone-link).

Legend used in Cited Findings: **[ALL]** = any Android phone with Link to Windows from Play Store; **[OEM]** = only phones with Link to Windows *preinstalled* by the OEM (Samsung, HONOR, OPPO/OnePlus/Realme, vivo/iQOO, ASUS ROG, Xiaomi, Surface Duo); **[SAMSUNG]** = Samsung only.

---

## Platform baseline: requirements, architecture, Windows 10 status, OEM tiers

### Takeaway
The baseline is Windows 11 (Windows 10 is dead as of 2025-10-14 and newer features are Windows-11-only), Android 10+ (Android 11+ for File Explorer and multi-app streaming), a Microsoft account signed in on both sides, and the two devices on the same Wi-Fi network (Android) with optional "sync over mobile data". Features split sharply into a universal tier (notifications, SMS, calls, photos, basic file send) and an OEM-preinstalled tier (app streaming, phone-screen mirroring, drag-and-drop, cross-device clipboard, instant hotspot, audio streaming).

### Cited Findings
- Core requirements (Android): "Windows 10 with the October 2022 update or later, or Windows 11" (Microsoft recommends latest Windows 11); "Android 10 or later"; phone and PC "must be on the same Wi-Fi network"; Link to Windows is "preinstalled on select Android, Samsung, HONOR, OPPO, ASUS, and vivo devices, or downloadable from Google Play or the Samsung Galaxy Store"; multiple Android profiles and work/school accounts are not supported; Android 13+ requires the runtime notification permission — [Microsoft Support: Phone Link requirements and setup](https://support.microsoft.com/en-us/topic/phone-link-requirements-and-setup-cd2a1ee7-75a7-66a6-9d4e-bf22e735f9e3)
- Both devices must be signed in with the same Microsoft account — [Wikipedia: Phone Link](https://en.wikipedia.org/wiki/Phone_Link); Microsoft moderators repeatedly cite "same Microsoft account" as the first troubleshooting step — [Microsoft Q&A](https://learn.microsoft.com/en-us/answers/a/12655691)
- Additional Android-only options in Phone Link settings: file save location, audio player, Instant Hotspot setup, cross-device copy and paste "where supported", wallpaper sync, and "syncing over mobile data" — [Microsoft Support: requirements and setup](https://support.microsoft.com/en-us/topic/phone-link-requirements-and-setup-cd2a1ee7-75a7-66a6-9d4e-bf22e735f9e3)
- Windows 10: "Support for Windows 10 has ended on October 14, 2025" is now printed inside Microsoft's own Phone Link transfer-features article, which keeps a separate legacy Windows 10 section — [Microsoft Support: Seamlessly transfer content](https://support.microsoft.com/en-US/Windows/apps/phonelink/seamlessly-transfer-content-between-your-devices); Windows 10 EOS confirmed — [Microsoft Support KB5056949](https://support.microsoft.com/kb/5056949). All features introduced since 2024 (File Explorer, webcam, Start menu panel, Resume, Expanded screen, Lock PC) list "Windows 11" as the PC requirement (see sections below). Windows 10 users report Phone Link "all of a sudden has started generating errors" (March 2026) — [Microsoft Q&A](https://learn.microsoft.com/en-au/answers/questions/5834060/phone-link-generating-errors). No official statement that Phone Link itself was pulled from Windows 10 was found.
- Windows 11 Settings > Bluetooth & devices > Mobile devices: requires Windows 11, Android 10+, same Wi-Fi, Link to Windows 1.23112.189 or later; master toggle "Allow this PC to access content and capabilities from your mobile devices"; per-device toggles "Show mobile device in File Explorer", "Use as a connected camera", "Get new photo notifications" — [Microsoft Support: Manage Mobile devices in Windows](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/manage-mobile-devices-in-windows)
- CDEH is the Windows component behind the Settings > Mobile devices features; "The Phone Link app is not needed for the integration to work" (File Explorer); users may need to update "Cross Device Experience Host" from the Microsoft Store — [Beebom](https://beebom.com/access-android-phone-storage-windows-11-file-explorer); [Windows Latest, Oct 2024](https://www.windowslatest.com/2024/10/28/bye-usb-file-explorer-gets-android-storage-integration-on-windows-11-windows-10)
- OEM tier definition: the supported-devices page lists which models get "Link to Windows (pre-installed)", "Phone screen", "Apps", "RCS", "Task Continuity API". Preinstalled list (late 2026) includes Samsung Galaxy Z Flip8/Fold8/Fold8 Ultra, Tab S11/S11 Ultra, S26/S26+/S26 Ultra and a long back-catalogue of Galaxy A/F/M/Note/S/Z/XCover/Quantum/Tab; HONOR Magic4 Pro and Magic6 series; OnePlus, OPPO Reno/Find, Realme; ASUS ROG Phone 8 series; vivo X Fold/X/V/T, iQOO; Xiaomi 14T series; Surface Duo and Duo 2 — [Microsoft Support: Supported devices](https://support.microsoft.com/en-us/help/4551890/supported-devices-for-your-phone-experiences)
- Microsoft removes old models from the supported list (e.g., Galaxy A02s "is no longer included in the supported device list") — [Microsoft Q&A](https://learn.microsoft.com/en-us/answers/questions/5821961/my-samsung-a02s-no-longer-has-the-link-to-windows)
- Samsung has discontinued DeX for PC on One UI 7+ and points users to Link to Windows, while noting Link to Windows lacks three DeX capabilities: full-screen app windows, USB connection, and an Android desktop on the PC (page last updated 2026-05-06) — [Samsung Support](https://www.samsung.com/hk_en/support/apps-services/changes-to-the-way-you-connect-samsung-galaxy-mobile-devices-to-pcs/)
- Historical timeline: Your Phone announced Build 2018 (2018-05-07), shipped in Windows 10 1809; Bluetooth calls for all Android 2020-02-20; renamed Phone Link / Link to Windows March 2022; iOS support April 2023 (Windows 11 only) — [Wikipedia](https://en.wikipedia.org/wiki/Phone_Link)

### Inferences
- For a Mac clone, "universal tier" features are the ones implementable with standard Android APIs (NotificationListenerService, SMS provider, telecom/Bluetooth HFP, MediaStore, share-sheet). The OEM tier relies on privileged system-signed hooks (app remoting, clipboard, hotspot control) that a third-party app cannot replicate without Shizuku/ADB or a MediaProjection-based approach.
- Microsoft's direction since 2024 is to dissolve Phone Link into the Windows shell (Settings, File Explorer, Start, taskbar) via CDEH, with the Phone Link app becoming one surface among several.

### Gaps
- No single official page enumerates every feature's requirements; the per-feature minimums below were assembled from a dozen Microsoft pages that are inconsistent (e.g., Android 9 vs 10 for Apps in different locales).
- Could not retrieve the Google Play listing (HTTP 403) or Exodus Privacy permission dumps (503/connection refused) for an authoritative Android permission list.

---

## Messaging (SMS / MMS / RCS)

### Takeaway
Phone Link reads and sends SMS/MMS (images and GIFs) via the Android SMS provider, shows only the last 30 days of threads, cannot delete or manage messages, does not support sending to group chats, and supports RCS only on Samsung phones with Samsung Messages as the default app (2 MB image cap, no typing indicators or read receipts). Google Messages RCS is not supported; no default-SMS-app requirement exists for plain SMS.

### Cited Findings
- [ALL] Phone Link "supports SMS and MMS, so you can send photos and GIFs from your PC"; RCS "only on select Samsung devices"; Image button picks from recent Android photos or "Browse this PC"; GIF and emoji pickers have search bars — [Microsoft Support: Send and receive text messages](https://support.microsoft.com/en-gb/windows/apps/phonelink/send-and-receive-text-messages-from-your-pc)
- [ALL] History window: Android shows "texts sent or received in the last 30 days" "To minimize network bandwidth and maximize performance" — [same](https://support.microsoft.com/en-gb/windows/apps/phonelink/send-and-receive-text-messages-from-your-pc)
- [ALL] "You can't manage or delete messages on your PC" — [same](https://support.microsoft.com/en-gb/windows/apps/phonelink/send-and-receive-text-messages-from-your-pc)
- [ALL] "Group messages are not currently supported" (sending); when Phone Link cannot tell a message was to a group it shows it in the individual's thread and "The responses to these messages will go to the individual sender, not the group chat"; a setting "Show messages to group chats in individual conversations" can be turned off — [Microsoft Support: Troubleshooting messages](https://support.microsoft.com/en-us/help/4539634/troubleshooting-for-messages-in-the-your-phone-app)
- [ALL] Third-party messaging apps as primary SMS app can cause missing messages: "You may see missing messages in the Phone Link if you're using a third-party app as your primary messaging platform." Regular SMS/MMS "will work as expected" — [same](https://support.microsoft.com/en-us/help/4539634/troubleshooting-for-messages-in-the-your-phone-app)
- MMS media limitation per Wikipedia: text messaging covers SMS and MMS "but not images, video, or audio in MMS" (this conflicts with Microsoft's statement that photos/GIFs can be sent; most likely refers to *receiving* rich MMS attachments) — [Wikipedia](https://en.wikipedia.org/wiki/Phone_Link)
- [SAMSUNG] RCS: "RCS works on Phone Link when the phone's default message is Samsung Message"; device list = Galaxy S10 through S25, Note10/20, Z Fold3–Fold8, Z Flip3–Flip7/Flip7 FE; availability "depends on the mobile operator network that you use and the country you live in" — [Microsoft Support: Supported devices](https://support.microsoft.com/en-us/help/4551890/supported-devices-for-your-phone-experiences)
- [SAMSUNG] RCS limits: "The Phone Link currently supports image downloads that are up to 2MB in size"; typing indicators and read receipts "are not supported"; "RCS is supported only when Samsung Messages is set as your default messaging app" — [Microsoft Support: Troubleshooting messages](https://support.microsoft.com/en-us/help/4539634/troubleshooting-for-messages-in-the-your-phone-app)
- Privacy: with Messages permission granted, "sensitive data such as 2-factor authentication SMS codes can be visible in Phone Link" — [Microsoft Support: requirements](https://support.microsoft.com/en-us/topic/phone-link-requirements-and-setup-cd2a1ee7-75a7-66a6-9d4e-bf22e735f9e3)
- Messages search: the Messages tab has a search bar "but it only finds messages already synced to Windows 11" (i.e., within the 30-day window) — [Windows search result summary citing Phone Link coverage](https://www.makeuseof.com/tried-microsofts-phone-link-again-2026-its-nothing-like-i-remember/) (secondary; see Gaps)
- Message notifications support inline reply and "mark as read" from the Windows notification — [Microsoft Support: View and manage mobile notifications](https://support.microsoft.com/en-us/windows/apps/view-and-manage-mobile-notifications-on-your-pc)
- Rumored (July 2026, Windows Central via Pureinfotech/Android Authority): a standalone Windows "Messages" app that syncs SMS conversations and can be pinned to Start/taskbar — "still in development and may not ship publicly" — [Pureinfotech](https://pureinfotech.com/windows-11-new-phone-link-integration-features/); [Android Authority](https://www.androidauthority.com/microsoft-more-deeply-integrating-android-in-windows-3686649/)

### Inferences
- Phone Link does not need to be the default SMS app; it reads the SMS/MMS content provider (requires READ_SMS/SEND_SMS permissions) and sends via SmsManager. The 30-day cap and no-delete are product decisions, not platform limits; a clone can do better (full history, delete, mark-read).
- Emoji reactions, message search beyond 30 days, and dual-SIM selection are not documented anywhere by Microsoft, which strongly suggests they are absent.

### Gaps
- No official statement on dual-SIM handling, reactions, or MMS attachment size cap for non-RCS MMS.
- Messages search behaviour is only sourced from secondary coverage.

---

## Calls

### Takeaway
Calls are relayed over classic Bluetooth using the Hands-Free Profile: the PC acts as an HFP headset for the phone, so the PC's Bluetooth adapter must expose "Hands-Free Telephony". Phone Link provides a dialer, contact search, 90 days of call history (Android) / 100 recent calls (iPhone), mute, DTMF keypad and transfer-to-phone, but no call-log management and fragile audio-device routing.

### Cited Findings
- [ALL] Calling "requires Bluetooth capability on both your PC and on your Android device"; first use prompts for permissions on the phone; features: search contacts by name/number or type on dial pad; separate small call window with Mute (after expanding), keypad dropdown for DTMF, "Transfer to phone"; Calls section lists recent calls; "Android shows calls from the last 90 days. iPhone shows up to 100 recent calls"; recent calls cannot be managed/deleted on PC; after transfer to Android only the phone can mute — [Microsoft Support: Make and receive phone calls from your PC](https://support.microsoft.com/en-us/windows/apps/make-and-receive-phone-calls-from-your-pc)
- Emergency disclaimer: Phone Link "is not a replacement for a primary telephone service", calls may fail from "power loss, Bluetooth issues, distance between the PC and phone" — [same](https://support.microsoft.com/en-us/windows/apps/make-and-receive-phone-calls-from-your-pc)
- Minimum versions: Android 10+, Windows 11 or Windows 10 May 2019 Update+ (calls page) — [Microsoft Support: Setting up calls](https://support.microsoft.com/en-us/windows/apps/phonelink/setting-up-calls-in-the-phone-link)
- HFP requirement: "To make calls, your computer's Bluetooth device needs to support HFP (Hands-Free Profile). You can check Device Manager under Bluetooth for a Hands-Free Telephony entry" — [Microsoft Q&A](https://learn.microsoft.com/en-us/answers/a/2058383); HP forum: look for "Bluetooth Hands-Free Audio" device — [HP Community](https://h30434.www3.hp.com/t5/Desktop-Wireless-and-Networking/MS-Phonelink-and-New-HP-Omni-Desktop-Not-allowing-Audio-on/m-p/9410604)
- Audio-routing complaints: no option in Phone Link to pick which PC audio device the call uses; routing to PC "not sticking", phone "snaps back" to its default — [Microsoft Q&A threads via search](https://learn.microsoft.com/en-us/answers/a/7834814); Microsoft troubleshooting: disconnect other Bluetooth accessories that interfere, use a wired headset if echo — [Microsoft Support: Troubleshooting calls](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/troubleshooting-calls-in-the-Phone-Link)
- iPhone: "Phone Link does not support relay calls from your iPhone to your headset over Bluetooth" — [same troubleshooting page](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/troubleshooting-calls-in-the-Phone-Link)
- Calls over Bluetooth became available for all Android phones 2020-02-20 — [Wikipedia](https://en.wikipedia.org/wiki/Phone_Link)
- Caller notifications offer "Call back", "Add a reminder", or "Message" the caller — [Microsoft Support: notifications](https://support.microsoft.com/en-us/windows/apps/view-and-manage-mobile-notifications-on-your-pc)

### Inferences
- Call signalling (dial, answer, hang up, DTMF, call list) travels over the Wi-Fi/cloud data channel while voice travels over Bluetooth HFP (SCO). On a Mac, macOS has no public HFP "audio gateway/headset role" API for third parties, so a clone must either rely on the phone's own HFP to Mac (macOS does act as HFP headset for iPhone only) or stream call audio itself over Wi-Fi.

### Gaps
- Microsoft never documents HFP by name on its support pages; it is only confirmed in Q&A answers. Exact codec (CVSD vs mSBC/wideband) is undocumented.
- No data on whether in-call recording, call waiting, or conference controls exist (none documented, presumably absent).

---

## Notifications

### Takeaway
Phone Link mirrors every dismissable Android notification via the NotificationListenerService permission, with per-app on/off and per-app banner-vs-feed, bidirectional dismissal, inline reply for messaging notifications, pin/mute actions, and badge/sound suppression by Windows Focus/Battery saver. There is no DND sync (DND state is only the phone's Android 15 "Modes" allow-listing of Link to Windows), and Android 15's sensitive-notification redaction hides OTP codes.

### Cited Findings
- [ALL] Android: "All notifications appear except those that can't be dismissed on the phone"; per-app levels: feed only (Phone Link, Start menu, Notification Center), feed + Windows banner, or off; Settings > Features > Notifications > "View apps" lists only apps that have already sent a notification — [Microsoft Support: View and manage mobile notifications](https://support.microsoft.com/en-us/windows/apps/view-and-manage-mobile-notifications-on-your-pc)
- [ALL] "Dismissing a notification on either device dismisses it on the other"; X per item, "Clear all" (shortcut Ctrl+Alt+K); "..." menu offers Pin and Mute app for a chosen duration; "Turn off notifications from phone" per app — [same](https://support.microsoft.com/en-us/windows/apps/view-and-manage-mobile-notifications-on-your-pc); [Microsoft Support: Keyboard shortcuts](https://support.microsoft.com/en-us/windows/apps/phonelink/keyboard-shortcuts-for-phone-link)
- Inline actions: Messages → inline reply or mark read; Calls → reminder, call back, message; other apps: **if Link to Windows was preinstalled [OEM], clicking opens the app via app remoting on the PC; if installed from the Play Store [ALL], "you must use the phone to open the notification"** — [same](https://support.microsoft.com/en-us/windows/apps/view-and-manage-mobile-notifications-on-your-pc)
- Causes of missing notifications: Android battery optimization (recommend "Don't optimize" for Link to Windows); Samsung Secure Folder app notifications never sync; lost notification-access permission (toggle off/on); **Android 15 Sensitive Notifications** — Phone Link shows "Sensitive notification content hidden" for 2FA/OTP; PC side: low battery, Battery saver, Focus assist suppress notifications — [Microsoft Support: Troubleshooting notifications](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/troubleshooting-notifications-in-the-Phone-Link)
- Android 15+ DND: user must add Link to Windows under Settings > Do Not Disturb > Modes/Schedules so it keeps working during DND; "Another app or Sleep/Focus mode may override it" — [Microsoft Support: requirements](https://support.microsoft.com/en-us/topic/phone-link-requirements-and-setup-cd2a1ee7-75a7-66a6-9d4e-bf22e735f9e3)
- Android 13+ runtime POST_NOTIFICATIONS permission required for Link to Windows — [same](https://support.microsoft.com/en-us/topic/phone-link-requirements-and-setup-cd2a1ee7-75a7-66a6-9d4e-bf22e735f9e3)
- Rumored taskbar flyout with phone Do Not Disturb toggle (July 2026, not shipped) — [Pureinfotech](https://pureinfotech.com/windows-11-new-phone-link-integration-features/)
- Hands-on 2026: notifications worked and could be tapped to follow up on Galaxy S23; iPhone notifications are "view-only" and tapping Reddit/WhatsApp/YouTube opens the website — [MakeUseOf, 2026-08-16](https://www.makeuseof.com/tried-microsofts-phone-link-again-2026-its-nothing-like-i-remember/)

### Inferences
- No evidence of actual DND *synchronisation* (toggling phone DND from PC or mirroring PC Focus to phone) shipping as of Nov 2026; it exists only as a July 2026 rumor.
- "Badge" support is Windows-side: Phone Link's taskbar icon and the Start panel show counts; Microsoft documents no per-app badge counts.

### Gaps
- Microsoft does not document notification icon/large-image fidelity, notification action buttons beyond reply/mark-read, or whether notification "channels" are honoured.

---

## Photos

### Takeaway
The Phone Link Photos tab (last 2,000 camera-roll photos, no video, one-at-a-time delete, drag to desktop, Save as, open in Photos/Snipping Tool) is being **retired on Windows 11 since November 2025** in favour of browsing the phone through File Explorer (online-only files via CDEH, Android 11+, Link to Windows 1.24072.258.0+). "Get new photo notifications" pops a Windows toast for every new photo/screenshot that opens in Snipping Tool.

### Cited Findings
- [ALL] "view and interact with your most recent 2,000 photos from your Android device's camera roll on your PC"; enable via Settings > Features > Photos — [Microsoft Support (search summary of Phone Link photos pages)](https://support.microsoft.com/en-us/windows/apps/phonelink/setting-up-photos-in-the-phone-link); confirmed 2,000 — [Wikipedia](https://en.wikipedia.org/wiki/Phone_Link)
- Photos tab actions: drag to desktop to save a copy; "Save as" to a folder; open in Windows Photo Editor "Save a copy" (original unchanged); Share by email or to an app; copy/paste into Office/email/desktop but "not directly into a text message"; Delete removes from phone local storage only (not cloud backups), one photo at a time, greyed out until done; toggle to disallow deletion under Settings > Features > Photos; requires granting photo access on Android "either to Camera & Screenshots folders or to all media" — [Microsoft Support: View and manage photos from your Android device](https://support.microsoft.com/en-US/Windows/Apps/Photos/view-and-manage-photos-from-your-android-device-on-your-pc)
- New photo notifications: Settings > Bluetooth & devices > Mobile devices > Manage devices > "Get new photo notifications"; clicking the toast after a photo or screenshot opens it in Snipping Tool to view/edit/share — [same](https://support.microsoft.com/en-US/Windows/Apps/Photos/view-and-manage-photos-from-your-android-device-on-your-pc)
- Photos tab removal: "you'll now find your mobile device's photos in File Explorer instead of the Photos tab in Phone Link. Files there are online-only, and deleting one removes it from the phone" — [Microsoft Support (search summary)](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/what-s-new-and-announcements-for-the-phone-link); PCWorld (2025-11-07): Microsoft is "handing it back to File Explorer", Phone Link app itself showed a notice; downsides: File Explorer "a bit clunky", loss of quick in-app view; "Phone Link doesn't support video" — [PCWorld](https://www.pcworld.com/article/2965868/microsoft-is-removing-one-of-the-best-features-of-phone-link.html)
- Insert phone photos into Office web apps (Android 10+, work/school account, Chrome/Edge/Safari/Firefox 104+; works over Wi-Fi or mobile data) — [Microsoft Support: View and manage photos](https://support.microsoft.com/en-US/Windows/Apps/Photos/view-and-manage-photos-from-your-android-device-on-your-pc); "Insert Photos and media to Office applications" requires Android 10+ — [Supported devices](https://support.microsoft.com/en-us/help/4551890/supported-devices-for-your-phone-experiences)
- Transport: Photos sync over Wi-Fi by default, over mobile data only if "sync over mobile data" is enabled — [Microsoft Support: requirements](https://support.microsoft.com/en-us/topic/phone-link-requirements-and-setup-cd2a1ee7-75a7-66a6-9d4e-bf22e735f9e3); Samsung "All files access" special permission is what grants photo and file sharing on Samsung — [same]

### Inferences
- Photo access is MediaStore-based and transferred over the Phone Link data channel (not MTP, not cloud storage), since it works wirelessly and only needs media permission; thumbnails stream and full files download on demand.
- The File Explorer replacement is objectively a regression in UX (no gallery grid, no quick delete controls), which Windows users complained about — a clone can keep a gallery view and add video.

### Gaps
- Microsoft does not state thumbnail resolution, whether screenshots count toward the 2,000, or whether HEIC/RAW are shown.

---

## File Explorer phone integration (Cross Device Experience Host)

### Takeaway
Since October 2024, Windows 11 can mount the Android phone's storage wirelessly as a node in File Explorer through CDEH, independent of the Phone Link app: browse/open/copy/move/rename/delete, one phone at a time, deletions kept 30 days in a phone-side "Recycle bin – Connected device" folder, local cache in `C:\Users\<user>\CrossDevice`.

### Cited Findings
- [ALL] Requirements: "An Android device running Android 11 or greater", "Link to Windows version 1.24072.258.0 or later", "A PC running Windows 11"; enable via Settings > Bluetooth & devices > Mobile devices > Manage devices > "Show mobile device in File Explorer"; capabilities: browse folders, open, copy, move, rename, delete, transfer wirelessly; "Only one mobile device can be displayed in File Explorer at a time"; deleted files go to "Recycle bin – Connected device" on the phone for 30 days; local copies live in `C:\Users\<your username>\CrossDevice` — [Microsoft Support: Setting up and using your phone in File Explorer](https://support.microsoft.com/topic/setting-up-and-using-your-phone-in-file-explorer-45ee7712-622c-4a9c-b9aa-a77fb145635e)
- Rollout began October 2024; CDEH is the system component; Phone Link app not required — [Windows Latest, 2024-10-28](https://www.windowslatest.com/2024/10/28/bye-usb-file-explorer-gets-android-storage-integration-on-windows-11-windows-10); [Beebom](https://beebom.com/access-android-phone-storage-windows-11-file-explorer); [9to5Google, 2024-10-29](https://9to5google.com/2024/10/29/android-files-access-windows/)
- Files appear online-only; deleting removes from phone; copy to PC first to keep — [Microsoft "What's new" via search](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/what-s-new-and-announcements-for-the-phone-link)
- Mobile devices settings page requires Link to Windows 1.23112.189+ and same Wi-Fi — [Microsoft Support: Manage Mobile devices](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/manage-mobile-devices-in-windows)

### Inferences
- Technically this is a Windows cloud-files (placeholder) provider backed by a Wi-Fi LAN channel to the phone, which explains "online-only" semantics and the local cache folder. The Mac analogue would be a File Provider extension or an FUSE/SMB mount.

### Gaps
- No documented file-size or file-type limits, transfer speeds, or whether it works over mobile data / different subnets.

---

## App streaming ("Apps"), Phone screen mirroring, Expanded screen

### Takeaway
App streaming (individual Android apps in resizable Windows windows, multiple apps at once, pinned to Start/taskbar, mouse/keyboard/touch/pen input, optional audio to PC on Samsung) and whole-screen mirroring are **[OEM]-only** (Link to Windows preinstalled: Samsung, HONOR, OPPO/OnePlus/Realme, ASUS ROG, vivo/iQOO, Xiaomi, Surface Duo), over Wi-Fi, with Expanded screen (apps relaunch in a tablet layout using ~90% of the desktop) shipping to everyone with Phone Link 1.25112.36.0 in January 2026.

### Cited Findings
- [OEM] Apps: "select Samsung and HONOR, OPPO, and ASUS devices in select markets running Android 10 or greater that have Link to Windows pre-installed"; "Multiple apps experience (*): Android 11.0 or higher"; "Recent Apps experience (**): Android 10 or greater with One UI 3.1.1 or higher" (Samsung) — [Microsoft Support: Supported devices](https://support.microsoft.com/en-us/help/4551890/supported-devices-for-your-phone-experiences)
- Apps requirements: PC with Windows 10 May 2019 Update+ and DirectX 11 GPU; same Wi-Fi; Phone Link 1.20082.141.0+; HONOR/OPPO need Phone Link 1.22036.14.0+; Recent Apps need 1.21092.145.0+; **multiple apps**: Windows 10 May 2020 Update+, 8 GB RAM recommended, Android 11, Link to Windows (preinstalled) 2.1.05.6+ or 1.20104.15.0+, Phone Link 1.20104.20.0+; favorites, pin to Start/taskbar, separate windows — [Microsoft Support: Setting up Apps](https://support.microsoft.com/en-gb/windows/apps/phonelink/setting-up-apps-in-the-phone-link)
- Input: mouse, trackpad, keyboard, pen, touch; single-click = tap, click-hold = long press, drag = select, **right-click = back**, scroll wheel pages; "Some games and apps may not work with a mouse or keyboard. A touch-enabled PC is needed"; apps "run on your phone and are mirrored to the PC"; same Wi-Fi band (5 GHz or 2.4 GHz) recommended; Recent Apps shows up to three in notification-area flyout; known issue: Recent Apps prevents opening mobile Office apps — [Microsoft Support: Use apps from your Android device](https://support.microsoft.com/en-US/Windows/Apps/MobileApps/use-apps-from-your-android-device-on-your-pc)
- [SAMSUNG] Audio to PC: requires Samsung with One UI 5.0+, Phone Link 1.22092.214.0+, Link to Windows 1.22102.149.0+; "Honor and Surface Duo are not supported"; "Hear audio from" Computer/Phone under Settings > Features > Apps; audio permission granted in both "Link to Windows" and "Link to Windows Service" apps — [same](https://support.microsoft.com/en-US/Windows/Apps/MobileApps/use-apps-from-your-android-device-on-your-pc)
- Phone screen: "running Android 10 or greater that have Link to Windows installed (for some devices, it may be preinstalled)"; device list mirrors preinstalled list — [Supported devices](https://support.microsoft.com/en-us/help/4551890/supported-devices-for-your-phone-experiences); Samsung: "While screen mirroring, the phone's screen goes blank, but you can still use it directly"; phone and PC "can connect over the same network or via mobile data" — [Samsung Support](https://www.samsung.com/us/support/answer/ANS10001340/); Microsoft Wi-Fi troubleshooting says USB tethering does not work — [Microsoft Support help/4531315](https://support.microsoft.com/en-us/help/4531315)
- Screen mirroring can be launched from the Start menu panel (June 2025) for already-linked Android phones — [Windows Latest, 2025-06-05](https://windowslatest.com/2025/06/05/you-can-now-mirror-androids-screen-to-windows-11-from-the-start-menu); July 2025 Link to Windows refresh lists "Screen mirroring: Mirror your phone's screen to your PC" started from the phone — [Windows Insider Blog, 2025-07-24](https://blogs.windows.com/windows-insider/2025/07/24/previewing-a-refreshed-link-to-windows-experience-for-android-phones/)
- Expanded screen: Phone Link 1.25112.36.0, available to everyone 2026-01-07 after Insider testing; "Phone Link tells the phone to relaunch the same app in a wider layout, then streams that layout to the PC"; up to ~90% of desktop, cannot maximise to true full screen; some apps need restart, some don't support expanded layouts, WhatsApp "looks blurry"; only appears for phones on Microsoft's supported list — [Windows Latest, 2026-01-07](https://www.windowslatest.com/2026/01/07/windows-11s-almost-full-screen-android-apps-mirroring-now-available-for-everyone-via-phone-link-app-with-supported-phones); Dec 2025 hands-on: fonts don't scale in expanded mode — [Windows Latest, 2025-12-11](https://www.windowslatest.com/2025/12/11/microsoft-is-making-android-apps-streaming-on-windows-11-more-native-with-expanded-mode)
- Hands-on 2026 (Galaxy S23): app mirroring "worked well", remote access stays enabled without per-session prompt, streaming Age of Empires Mobile showed "no noticeable delay" — [MakeUseOf, 2026-08-16](https://www.makeuseof.com/tried-microsofts-phone-link-again-2026-its-nothing-like-i-remember/)
- Samsung's own comparison: Link to Windows lacks DeX's full-screen app windows, USB connection, and Android desktop — [Samsung Support](https://www.samsung.com/hk_en/support/apps-services/changes-to-the-way-you-connect-samsung-galaxy-mobile-devices-to-pcs/)
- Task Continuity API (OEM hook that powers Recent Apps/Recent Websites): Samsung One UI 3.1.1+, HONOR MagicOS 8.0+, OPPO ColorOS 14.0.1+ — [Supported devices](https://support.microsoft.com/en-us/help/4551890/supported-devices-for-your-phone-experiences)

### Inferences
- Multi-app streaming works by the OEM firmware launching apps on virtual displays (hidden from the phone screen) with injected input — a privileged capability. A Play-Store-installed Link to Windows gets at most whole-screen mirroring (MediaProjection) on Android 10+ and no input injection; that is exactly the ceiling a third-party Mac clone faces without ADB/Shizuku (scrcpy-style).
- Microsoft publishes no resolution/FPS/latency figures; the ~2018 note of "30ish" FPS is obsolete.

### Gaps
- No official numbers for stream resolution, bitrate, frame rate, max concurrent app windows, or latency.
- Whether phone-screen mirroring (as opposed to Apps) is now available on non-OEM phones installed from Play is ambiguous: the supported-devices page says "installed (for some devices, it may be preinstalled)" but lists only OEM models.

---

## Cross-device copy and paste (clipboard)

### Takeaway
Clipboard sync is [OEM]-only (Samsung One UI 2.1+, Surface Duo, HONOR, OPPO/OnePlus/Realme ColorOS 14+, ASUS ROG Phone 8, vivo X Fold3 Pro, Xiaomi 14T), text and images only, images over 1 MB resized, last-item-only (each copy replaces both clipboards), uses mobile data only if allowed. A newer Windows-native "Access PC's clipboard" path (Insider, Jul–Sep 2025) pushes PC clipboard items to Gboard/Samsung Keyboard; full clipboard-history sync is a July 2026 rumor.

### Cited Findings
- [OEM] Enable: Phone Link Settings > Features > Cross-device copy and paste > "Allow this app to access and transfer content I copy and paste between my phone and PC"; supported: Surface Duo and Android devices with "One UI version 2.1 or above", "select HONOR devices (1.22036.14.0 or later)", "OPPO devices (1.23093.0 or later)" (OnePlus, OPPO Find, OPPO Reno, Realme), ASUS "ROG Phone 8, ROG Phone 8 Pro, ROG Phone 8 Pro Edition", "vivo X Fold3 Pro", "Xiaomi 14T series" — [Microsoft Support: Seamlessly transfer content](https://support.microsoft.com/en-US/Windows/apps/phonelink/seamlessly-transfer-content-between-your-devices)
- Scope: "Only text and images transfer. Images over 1 MB are resized"; Secure Folder content cannot move back to the PC; "Each copy replaces the clipboard on both devices. Items aren't stored for later"; formatting may be lost; uses mobile data if "Use mobile data" is on in Link to Windows and no Wi-Fi — [same](https://support.microsoft.com/en-US/Windows/apps/phonelink/seamlessly-transfer-content-between-your-devices)
- Windows-native clipboard bridge: "Access PC's clipboard" toggle appeared in Dev-channel Insider builds July 2025; after enabling in Phone Link plus a system clipboard setting, items appear on Android; works best with Gboard or Samsung Keyboard — [9to5Google, 2025-09-03](https://9to5google.com/2025/09/03/microsoft-preparing-clipboard-sync-between-windows-and-android-with-gboard-support/); [Android Authority](https://www.androidauthority.com/phone-link-clipboard-remote-lock-3580203/)
- Link to Windows refresh (July 2025) shows "recently received files and clipboard items from your PC" in a Recent activity list — [Windows Insider Blog, 2025-07-24](https://blogs.windows.com/windows-insider/2025/07/24/previewing-a-refreshed-link-to-windows-experience-for-android-phones/)
- Reliability: Feb 2026 Q&A — PC→phone works, phone→PC not — [Microsoft Q&A](https://learn.microsoft.com/en-us/answers/questions/5792281/try-accessing-phone-clipboard-on-my-win11-laptop-v); Tech Community thread "Cross-device clipboard not working on Windows 11 25H2" — [Tech Community](https://techcommunity.microsoft.com/discussions/windows11/cross-device-clipboard-not-working-on-windows-11-25h2-phone-link-connected-sync-/4495811)
- Rumor: "Microsoft reportedly plans to sync the entire clipboard history"; "Today, only the last thing you copied is remembered" (2026-07-12) — [Android Authority](https://www.androidauthority.com/microsoft-more-deeply-integrating-android-in-windows-3686649/)

### Inferences
- Phone→PC clipboard capture on Android 10+ requires reading the clipboard while the app is in the foreground or being the active IME/system app, which is why Microsoft needs OEM hooks or keyboard integration; a clone will face the same restriction (Android 10 blocks background clipboard reads) unless it ships a keyboard or uses an accessibility/Shizuku path.

### Gaps
- Microsoft's dedicated cross-device copy-paste page (older URL) returned 404; the content above comes from the consolidated "Seamlessly transfer content" article.
- No documented max text length.

---

## File transfer (drag and drop, Windows Share / Send to PC, Nearby Share interplay)

### Takeaway
Two mechanisms: (1) [OEM] drag-and-drop inside Phone screen/Apps (Samsung on Windows 11; up to 100 files, 512 MB per file, no folders, no cloud-backed files, cancelled if window minimised); (2) [ALL] share-sheet transfer both ways (Windows Share > Phone Link; Android Share > Link to Windows "Send to PC"), Android 10+, Link to Windows 1.24032.518.0+, Phone Link 1.24032.156.0+, local files only, received at Downloads/"Sent from your PC" (phone) and Downloads\Phone Link (PC). "Send files" also lives in the Start menu panel and the refreshed Android app. Large files may be relayed via OneDrive. Nearby/Quick Share is a separate Google mechanism, not integrated.

### Cited Findings
- [ALL] File sharing requirements: Windows 11, Android 10+, Link to Windows 1.24032.518.0+, Phone Link 1.24032.156.0+; PC→Android: right-click > Share > Phone Link, saved to Downloads > "Sent from your PC"; Android→PC: Share drawer > Link to Windows > "Send to PC", keep page open until "Sent"; PC saves to Downloads\Phone Link (changeable); "Only locally saved files transfer. Cloud files transfer as links" — [Microsoft Support: Seamlessly transfer content](https://support.microsoft.com/en-US/Windows/apps/phonelink/seamlessly-transfer-content-between-your-devices)
- [OEM/SAMSUNG] Drag and drop: Windows 11 section lists Samsung only (Windows 10 legacy section listed Samsung, OPPO, HONOR, ASUS, vivo, Xiaomi); Link to Windows (preinstalled) 1.0.52.30+; same Wi-Fi; "Up to 100 files at once, of any type, except folders and files backed up to the cloud", "Maximum 512 MB per file", one operation at a time, touch/pen not supported, minimising Phone Link cancels; Android→PC from Gallery and Samsung My Files 11.1.00.121+; PC→Android lands in My Files, or directly into OneDrive/Outlook if dropped there; duplicates created on re-drag — [same](https://support.microsoft.com/en-US/Windows/apps/phonelink/seamlessly-transfer-content-between-your-devices); [Microsoft Support: File drag & drop](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/file-drag-drop-in-link-to-windows-pre-installed)
- Start menu "Send files" (Android and iPhone), previewed Dec 2024, Phone Link 1.24121.30.0+ — [Windows Insider Blog, 2025-01-28](https://blogs.windows.com/windows-insider/2025/01/28/seamless-phone-integration-from-the-start-menu-gets-even-better/); [Microsoft Support: Mobile device in Start Menu](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/mobile-device-in-start-menu)
- Refreshed Link to Windows (Jul 2025): "Send files: Transfer files from your phone to your PC within the app" — [Windows Insider Blog](https://blogs.windows.com/windows-insider/2025/07/24/previewing-a-refreshed-link-to-windows-experience-for-android-phones/)
- OneDrive relay for large files: Dec 2025 Q&A — a large send failed because "Phone Link was trying to use OneDrive to move your large file, and there is not enough free space in your OneDrive" — [Microsoft Q&A](https://learn.microsoft.com/en-us/answers/questions/5641742/during-file-sharing-large-file-cant-send-why)
- Rumored: drag files onto a taskbar phone icon (July 2026, not shipped) — [Android Authority](https://www.androidauthority.com/microsoft-more-deeply-integrating-android-in-windows-3686649/)
- Nearby/Quick Share: Google's separate Windows app; "no fixed maximum file size" — [Google Support](https://support.google.com/android/answer/13801258?hl=en) (not a Phone Link feature)
- Webpage sharing: Android browser Share > Link to Windows opens the page on the PC (successor to retired "Continue on PC") — [Microsoft Support: Share webpages using Link to Windows](https://support.microsoft.com/en-us/Windows/Apps/PhoneLink/share-webpages-using-link-to-windows)

### Inferences
- The share-sheet path appears to use LAN when available and a cloud (OneDrive) relay as fallback for large files when the devices are not co-located — the Q&A evidence is the only hint of this; Microsoft does not document the transport.

### Gaps
- No official size cap for the share-sheet transfer (the 512 MB / 100-file caps are documented only for OEM drag-and-drop).

---

## Instant Hotspot and mobile data sharing

### Takeaway
Instant Hotspot ([OEM]: Samsung One UI 4.1.1+, HONOR MagicOS 8.1+, OPPO/OnePlus/Realme ColorOS 14.1+, vivo Funtouch 15+) surfaces the phone's hotspot in the Windows 11 (22H2 build 22621+) Wi-Fi menu and lets the PC wake and join it without re-entering a password; needs PC Bluetooth and Wi-Fi, Phone Link 1.22092.211.0+, Link to Windows 1.22093.2.0+, and a hotspot-capable plan. No "shared Wi-Fi networks" (password sync) feature was found.

### Cited Findings
- Requirements and behaviour as above; setup: Phone Link Settings > Features > Instant Hotspot > "Setup Instant Hotspot" > Send Notification > Allow on phone; then Link to Windows > Instant Hotspot on; hotspot appears in PC Wi-Fi menu; "After initial setup, you can reconnect without re-entering the password each time"; "Mobile data charges may apply" — [Microsoft Support: Instant Hotspot](https://support.microsoft.com/en-US/Windows/experience/connectivity-networking/instant-hotspot)
- Initially Samsung-only (Oct 2022), later expanded to other OEMs with preinstalled Link to Windows — [Android Authority](https://www.androidauthority.com/android-instant-hotspot-windows-pc-3476424/); [PhoneArena](https://www.phonearena.com/news/phone-links-instant-hotspot-feature-is-now-available-on-more-than-just-samsung-phones_id162016)
- Samsung users can switch to their phone's mobile data from the PC's Wi-Fi menu — [Yahoo/ExtremeTech via search](https://tech.yahoo.com/computing/articles/windows-11-adds-remote-pc-161500189.html)

### Inferences
- Bluetooth is listed as a PC requirement, which is consistent with a BLE/Bluetooth signal used to wake the phone's hotspot before the PC joins over Wi-Fi (same pattern as Apple's Instant Hotspot) — but Microsoft does not state this.

### Gaps
- No Microsoft feature for syncing saved Wi-Fi network credentials phone↔PC was found.

---

## Phone status panel, media controls, Lock PC, wallpaper, "PC at a glance"

### Takeaway
Phone Link's header shows battery, connectivity and Do-Not-Disturb/Bluetooth/volume indicators, and an optional in-app audio player (prev/play-pause/next) driven by the phone's media notification (audio stays on the phone). The July 2025 Link to Windows refresh added the reverse direction on the phone: PC battery and Wi-Fi status, Lock PC (connected only), Send files, Recent activity, and on-phone onboarding.

### Cited Findings
- Audio player: enable Android notifications for the audio app, then Phone Link Settings > Personalization > "Show audio currently playing from my phone"; controls: previous, play/pause, next; "Audio still plays through the Android device or its connected speakers, not the PC"; some third-party players incompatible; Phone Link 1.20041.75.0+ — [Microsoft Support: Setting up audio controls](https://support.microsoft.com/en-US/Windows/Apps/phonelink/additional-features-and-settings-in-phone-link)
- Start menu panel shows "battery and connectivity status" plus Messages/Calls/Photos buttons and recent activities (Android) — [Microsoft Support: Mobile device in Start Menu](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/mobile-device-in-start-menu)
- Link to Windows refresh (Insider preview 2025-07-24; Phone Link 1.25062.83.0+, Link to Windows 1.25071.155+ via Play Beta): "PC at a glance: Check your PC's battery and Wi-Fi status from your phone"; "Lock PC: Remotely lock your PC, but only while it's connected"; Send files; Recent activity (received files and clipboard items); Screen mirroring; onboarding without a PC — [Windows Insider Blog](https://blogs.windows.com/windows-insider/2025/07/24/previewing-a-refreshed-link-to-windows-experience-for-android-phones/)
- Lock PC hands-on: sometimes "the app showed that my PC was locked, even when it wasn't"; PC image in the app doesn't match the real wallpaper — [Windows Latest, 2025-07-29](https://windowslatest.com/2025/07/29/windows-11s-new-android-integration-lets-you-control-pc-transfer-files-and-more-hands-on-demo); one report says the remote lock "does not require Bluetooth" — [Android Authority](https://www.androidauthority.com/phone-link-clipboard-remote-lock-3580203/); Lock PC now in GA builds per TechSpot listing — [TechSpot](https://www.techspot.com/downloads/3660-phone-link-app.html)
- Wallpaper sync option exists in Phone Link settings — [Microsoft Support: requirements](https://support.microsoft.com/en-us/topic/phone-link-requirements-and-setup-cd2a1ee7-75a7-66a6-9d4e-bf22e735f9e3)
- Rumored taskbar flyout with DND, vibrate, Find My Phone toggles (not shipped as of Jul 2026) — [Pureinfotech](https://pureinfotech.com/windows-11-new-phone-link-integration-features/)

### Inferences
- The DND / Bluetooth / volume *toggles* in the Phone Link header that many 2022–2024 walkthroughs showed are not documented on any current Microsoft support page retrieved; they appear to be [OEM]-dependent (they need system privileges to flip on Android). Treat as "present on OEM phones, unverified on others."

### Gaps
- Microsoft support has no page describing the DND/Bluetooth/volume toggles; their current status could not be confirmed from primary sources.
- Find My Phone / ring-my-phone: no evidence it has shipped.

---

## Continuity: Cross-Device Resume, Continue on PC, webpage sharing, Office/OneDrive, Edge

### Takeaway
"Resume" (May 2025 →) shows a taskbar badge to pick up an Android activity on the PC: originally OneDrive, now (Jan 2026 Release Preview builds 26100.7701/26200.7701) Spotify, WhatsApp, vivo Browser, with Office and Edge browsing reported but not yet on Microsoft's support page; third-party apps need Microsoft approval via the Continuity SDK. The old "Continue on PC" iOS/Android app was retired 2021-07-27 and replaced by share-sheet "Link to Windows" webpage sharing. Edge Drop is a separate Edge-account feature.

### Cited Findings
- Resume: supported apps on Microsoft's page — Spotify (tracks/podcasts), WhatsApp (chats), vivo Browser (vivo phones, continues in PC default browser); requirements: Windows 11, Android 10+, both online, phone linked via Link to Windows and listed under Mobile devices; appears as the app's icon on the taskbar with a phone badge; on by default; Settings > Apps > Resume to disable globally or per app — [Microsoft Support: Cross-device Resume](https://support.microsoft.com/en-us/windows/apps/phonelink/cross-device-resume-feature)
- Timeline: first introduced May 2025 limited to OneDrive; Spotify in Insider builds; Jan 2026 builds 26100.7701/26200.7701 (Release Preview) add Spotify, Office apps, Edge; Continuity SDK is a limited-access API needing Microsoft approval — [9to5Google, 2026-01-28](https://9to5google.com/2026/01/28/windows-11-android-cross-device-resume-spotify-office-browsing/); [Notebookcheck](https://www.notebookcheck.net/Microsoft-rolling-out-Spotify-cross-resume-between-Android-and-Windows-11-for-Insiders-more-apps-to-follow.1096079.0.html); M365 Copilot app files resume (Nov 2025) — [Windows Latest](https://www.windowslatest.com/2025/11/25/microsoft-is-using-windows-11-taskbar-to-resume-your-android-activities)
- "Continue on PC" app for iOS removed from App Store 2021-07-27, no longer supported — [Microsoft Support](https://support.microsoft.com/en-au/topic/continue-on-pc-is-going-away-5e805606-a8d2-4419-b2e0-51cb319c425a); replacement: browser Share > Link to Windows — [Microsoft Support: Share webpages](https://support.microsoft.com/en-us/Windows/Apps/PhoneLink/share-webpages-using-link-to-windows)
- Samsung's Link to Windows includes "Recent Apps and Recent Websites shortcuts" — [Samsung Support](https://www.samsung.com/hk_en/support/apps-services/changes-to-the-way-you-connect-samsung-galaxy-mobile-devices-to-pcs/)

### Inferences
- Resume is cloud-mediated (both devices must be online, not same-LAN), built on the Microsoft account graph; a Mac clone could implement an open equivalent with deep links.

### Gaps
- Microsoft Edge Drop was not researched in depth; it is an Edge sync feature independent of Phone Link.

---

## Camera: phone as Windows webcam

### Takeaway
Any Android 10+ phone with Link to Windows 1.24022.0+ on Windows 11 can be exposed as a system camera ("Use as a connected camera" in Settings > Mobile devices) over Wi-Fi via CDEH; the stream auto-rotates, a Link to Windows taskbar window offers refresh, and the phone can apply its own background effects.

### Cited Findings
- [ALL] Requirements: "PC running Windows 11 or later", "Android 10 or later", "Link to Windows version 1.24022.0 or later"; enable Settings > Bluetooth & devices > Mobile devices > device > "Use as connected camera"; phone appears as a camera in Windows Settings and apps; rotates landscape/portrait with the phone (rotation lock disables); camera permission must be granted to Link to Windows; refresh button in the Link to Windows window on the taskbar if the stream stalls; background effects can block video and must be disabled in the app — [Microsoft Support: Use your mobile device's camera](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/use-your-mobile-device-s-camera)
- Launch coverage (Feb–Apr 2024 Insider) cited Android 9 / Link to Windows 1.24012 and a required "Cross Device Experience Host Update" from the Store; the current page says Android 10 / 1.24022.0 — [Android Authority](https://www.androidauthority.com/android-phone-webcam-phone-link-3421537/); [Windows Central](https://www.windowscentral.com/software-apps/windows-11/youll-soon-be-able-to-use-your-high-resolution-smartphone-camera-as-a-webcam-natively-on-windows-11)

### Inferences
- Implemented as a virtual camera device driven by CDEH; the Mac analogue is a Camera Extension (CoreMediaIO) fed by a Wi-Fi stream.

### Gaps
- Resolution, frame rate, front/back switching and pause controls are not documented by Microsoft (news coverage mentioned front/back switching and a pause button at launch, but the support page does not).

---

## Windows 11 shell integration: Start menu companion panel, taskbar, 24H2/25H2 and 2025–2026 additions

### Takeaway
The Start menu "mobile device" panel (GA since KB5055627 / May 2025 on 24H2, Phone Link 1.25032.82.0+) shows battery/connectivity, Messages/Calls/Photos, recent activity, Send files, and (June 2025) a screen-mirroring launcher; Settings > Mobile devices (CDEH) hosts File Explorer, webcam, photo notifications, Resume. July 2026 reporting describes an internal prototype of a taskbar phone flyout, richer Start hub, clipboard-history sync, and a standalone Messages app — none shipped as of Nov 2026.

### Cited Findings
- Start menu panel: Android shows battery and connectivity, Messages, Calls, Photos, recent activities, Send Files; iPhone same minus Photos; requirements Windows 11, Phone Link 1.25032.82.0, same Wi-Fi (Android) / Bluetooth LE (iPhone), Microsoft Account; toggle at Settings > Personalization > Start > "Show mobile device in Start"; gradual rollout — [Microsoft Support: Mobile device in Start Menu](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/mobile-device-in-start-menu)
- Insider history: Android panel previewed 2024-06-21; file sharing Dec 2024; iPhone support + new-user onboarding 2025-01-28 (Beta 4805+/Dev 26120.3000+, Phone Link 1.24121.30.0+, BLE PC, not on Pro Education/Education SKUs) — [Windows Insider Blog, 2025-01-28](https://blogs.windows.com/windows-insider/2025/01/28/seamless-phone-integration-from-the-start-menu-gets-even-better/); [Windows Insider Blog, 2024-06-21](https://blogs.windows.com/windows-insider/2024/06/21/previewing-for-accessing-phone-link-features-from-the-start-menu/)
- GA: rolled out with KB5055627 for 24H2 (April/May 2025) — [Android Authority](https://www.androidauthority.com/phone-link-panel-windows-start-menu-3558774/); [Gizchina, 2025-05-19](https://www.gizchina.com/2025/05/19/windows-11-start-menu-now-has-a-phone-link-panel/)
- Screen-mirroring button in Start panel (June 2025) — [Windows Latest](https://windowslatest.com/2025/06/05/you-can-now-mirror-androids-screen-to-windows-11-from-the-start-menu)
- 2026 roadmap (rumor, Windows Central sources, 2026-07-12/13): taskbar phone icon + flyout (DND, vibrate, Find My Phone, drag-to-share), Start "Phone Companion" with scrolling recent messages/photos and hover previews, full clipboard history sync, standalone Messages app; "still in development and may not ship publicly" — [Pureinfotech](https://pureinfotech.com/windows-11-new-phone-link-integration-features/); [Android Authority](https://www.androidauthority.com/microsoft-more-deeply-integrating-android-in-windows-3686649/)
- Phone Link UI: tabbed navigation since March 2022 redesign — [Microsoft Support: Introducing Phone Link](https://support.microsoft.com/en-US/Windows/Apps/phonelink/introducing-microsoft-phone-link-and-link-to-windows)

### Inferences
- Nothing in the retrieved sources ties a feature specifically to 25H2 beyond the Jan 2026 Resume expansion builds (26200.x = 25H2) and user reports of connection regressions on 25H2.

### Gaps
- No Microsoft release notes enumerate per-version Phone Link changes for Sept–Nov 2026; the only data points are version numbers from TechSpot/Wikipedia.

---

## Setup and pairing flow, Android permissions

### Takeaway
Pairing: Phone Link on PC (signed into Microsoft account) shows a QR code (or manual code); phone installs Link to Windows (aka.ms/yourpc), signs in with the same account, scans QR with camera, then grants a cascade of Android runtime permissions (notifications access, SMS, contacts, call log, phone, media/photos or All-files-access on Samsung, location optional, camera for webcam, Bluetooth pairing for calls). From July 2025 onboarding can start on the phone without a PC. Removal is via Phone Link Settings > My Devices or Settings > Mobile devices.

### Cited Findings
- Steps: open Phone Link, sign in, install Link to Windows via aka.ms/yourpc, sign in with same account, "Pair with QR code" (or "Pair manually"), phone: "Link your phone and PC" > Continue > grant camera > scan > accept additional Android permissions > Done; additional devices via aka.ms/yourphoneqrc — [Microsoft Support: requirements and setup](https://support.microsoft.com/en-us/topic/phone-link-requirements-and-setup-cd2a1ee7-75a7-66a6-9d4e-bf22e735f9e3)
- Settings-based pairing: Settings > Bluetooth & devices > Mobile devices > "Allow this PC to access content and capabilities from your mobile devices" > Add device > scan QR > grant permissions — [Microsoft Support: Manage Mobile devices](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/manage-mobile-devices-in-windows)
- Android permissions documented: Android 13+ notification permission; Location ("Allow only while using the app" / "Ask every time" / "Don't allow"; shares GPS and Wi-Fi/cell beacon data for local search, time zone, weather widgets); Samsung "All files access" special access (disabling removes photo and file sharing); Android 15 DND Modes allow-listing — [Microsoft Support: requirements and setup](https://support.microsoft.com/en-us/topic/phone-link-requirements-and-setup-cd2a1ee7-75a7-66a6-9d4e-bf22e735f9e3); photos need media access "either to Camera & Screenshots folders or to all media" — [Microsoft Support: photos](https://support.microsoft.com/en-US/Windows/Apps/Photos/view-and-manage-photos-from-your-android-device-on-your-pc); calls prompt for permissions on first call — [Microsoft Support: calls](https://support.microsoft.com/en-us/windows/apps/make-and-receive-phone-calls-from-your-pc); audio streaming needs permissions in both "Link to Windows" and "Link to Windows Service" apps — [Microsoft Support: Use apps](https://support.microsoft.com/en-US/Windows/Apps/MobileApps/use-apps-from-your-android-device-on-your-pc)
- Phone-first onboarding (Jul 2025): "Set up Link to Windows from your Android phone without a PC, with contextual permission prompts" — [Windows Insider Blog](https://blogs.windows.com/windows-insider/2025/07/24/previewing-a-refreshed-link-to-windows-experience-for-android-phones/)
- Third-party permission audits: Exodus Privacy lists 51 permissions and 3 trackers for version 1.23112.175.0 (Jan 2024) — [Exodus Privacy](https://reports.exodus-privacy.eu.org/en/reports/258651); AppGoblin scans (Oct–Nov 2025) list location, network state, Wi-Fi state and Bluetooth permissions — [AppGoblin](https://appgoblin.info/apps/com.microsoft.appmanager/sdks)
- Setup time in 2026 hands-on: ~15 minutes including permissions on Galaxy S23 — [MakeUseOf](https://www.makeuseof.com/tried-microsofts-phone-link-again-2026-its-nothing-like-i-remember/)
- Unlink: Phone Link Settings > My Devices > Remove; Settings > Mobile devices — [Microsoft Support: Remove your mobile device](https://support.microsoft.com/en-us/windows/apps/phonelink/remove-your-mobile-device-from-phone-link-link-to-windows-and-windows-settings)

### Inferences
- The permission set implies these Android APIs: NotificationListenerService, READ/SEND_SMS + RECEIVE_MMS, READ_CONTACTS, READ_CALL_LOG, READ_PHONE_STATE/ANSWER_PHONE_CALLS, READ_MEDIA_IMAGES (or MANAGE_EXTERNAL_STORAGE on Samsung), CAMERA, BLUETOOTH_CONNECT, ACCESS_FINE_LOCATION (optional), plus a foreground service — a clone needs the same.

### Gaps
- Could not fetch the Play Store listing (HTTP 403) or an Exodus report (503) during this session, so the exact current manifest permission list is not reproduced here.

---

## iPhone subset (for context)

### Takeaway
iPhone support (iOS 16+, Windows 11 only, BLE-capable PC, April 2023 →) is a Bluetooth bridge: calls, SMS/iMessage-as-SMS sending without history or media, view-only notifications (web links only), contacts, battery and now-playing. No photos, files, app streaming, clipboard or Resume; Start-menu "Send files" was added Jan 2025.

### Cited Findings
- Requirements: Windows 10 May 2019 Update+ or Windows 11 (Microsoft page), PC with Bluetooth LE, iOS 16+, optional Link to Windows iOS app 1.23031.2+; iPhone toggles "Share System notifications", "Show Notification", "Sync Contacts" — [Microsoft Support: requirements](https://support.microsoft.com/en-us/topic/phone-link-requirements-and-setup-cd2a1ee7-75a7-66a6-9d4e-bf22e735f9e3); Wikipedia says iOS support is Windows 11 only — [Wikipedia](https://en.wikipedia.org/wiki/Phone_Link)
- Messages: history kept only while Bluetooth connected ("all message history will disappear"); no images/GIFs/Memoji (emoji OK); group messages only visible as notifications, reply on iPhone; only messages sent/received via Phone Link while connected are visible — [Microsoft Support: messages](https://support.microsoft.com/en-gb/windows/apps/phonelink/send-and-receive-text-messages-from-your-pc); [Troubleshooting messages](https://support.microsoft.com/en-us/help/4539634/troubleshooting-for-messages-in-the-your-phone-app)
- Calls: up to 100 recent calls; phone can stay in pocket within Bluetooth range; no relay to headset — [Microsoft Support: calls](https://support.microsoft.com/en-us/windows/apps/make-and-receive-phone-calls-from-your-pc)
- Notifications: from Notification Center; supported apps open web version; otherwise handle on phone — [Microsoft Support: notifications](https://support.microsoft.com/en-us/windows/apps/view-and-manage-mobile-notifications-on-your-pc)
- Start menu panel for iPhone: battery, connectivity, Messages, Calls, recent activity, Send files (no Photos) — [Microsoft Support: Start Menu](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/mobile-device-in-start-menu)
- Reviews: no file/image transfer either direction (pre-2025), no mirroring, no clipboard — [TWiT guide](https://twit.tv/posts/tech/how-link-iphone-windows-11-what-you-can-and-cant-do); [Tom's Guide](https://www.tomsguide.com/computing/i-paired-my-iphone-16-with-a-windows-pc-and-microsoft-phone-link-cant-compete-with-a-macbook); 2026: pairing "complicated", calls only cellular, music can't stream — [MakeUseOf](https://www.makeuseof.com/tried-microsofts-phone-link-again-2026-its-nothing-like-i-remember/)

### Inferences
- The iPhone path uses standard Bluetooth profiles (HFP, PBAP, MAP, ANCS) which is why it is history-less and view-only; irrelevant to an Android→Mac clone except as a reminder that BLE/ANCS-style bridges are the fallback when no companion app is possible.

### Gaps
- Not researched further by design (brief context only).

---

## Reliability and user complaints (what to do better)

### Takeaway
The dominant complaints are: connection drops and the "QR code again" loop (battery optimisation killing Link to Windows, VPN kill-switches, Windows updates on 24H2/25H2, PC lock/logoff), delayed or missing notifications (Android 15 sensitive redaction, Focus/Battery saver), account-bound sign-in outages (Aug 2026), fragile call audio routing, clipboard one-way failures, feature fragmentation by OEM, and Microsoft moving features out of the app (Photos → File Explorer) without asking.

### Cited Findings
- Connection drops right after pairing; fixes: same Microsoft account, disable Battery saver, exempt Link to Windows from battery optimisation — [Microsoft Q&A](https://learn.microsoft.com/en-us/answers/a/12655691)
- "Phone Link will not connect ... or will connect and then immediately disconnect and display a QR code"; "repeated posts on this same exact problem on Windows 11 25H2 on Reddit"; advisor suggested rolling back a Windows update — [Microsoft Q&A via search](https://learn.microsoft.com/en-us/answers/questions/5824129/phone-link-issues)
- Pixel 6a / Android 16 / 24H2: disconnects when PC is logged off ("by design"), reconnects ~5 min after login — [Microsoft Tech Community, Oct 2025](https://techcommunity.microsoft.com/discussions/windows11/upadted-28-oct-2025--phone-link-disconnects-w11-pixel-6a-version-16/4460293)
- VPN: link goes offline with VPN active; disabling kill switch helped — [Microsoft Q&A via search](https://learn.microsoft.com/en-us/answers/a/7634830)
- Aug 21, 2026 sign-in outage: "a rapidly growing number of users are reporting the exact same Phone Link behavior today, with the Continue button doing nothing" (independent advisor, citing r/PhoneLink; unconfirmed by Microsoft) — [Microsoft Q&A via search](https://learn.microsoft.com/en-us/answers/a/12655691)
- Notifications: battery optimisation, Secure Folder, lost notification access, Android 15 sensitive notifications, Focus assist/Battery saver — [Microsoft Support: Troubleshooting notifications](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/troubleshooting-notifications-in-the-Phone-Link); Link to Windows "running in the background 24/7" battery concern — [Norton Community](https://community.norton.com/t/how-to-stop-link-to-windows-app-from-running-in-the-background-24-7/517325)
- Call audio routing not selectable / not sticking; echo; HFP adapter requirement — [Microsoft Q&A](https://learn.microsoft.com/en-us/answers/a/2058383); [Microsoft Support: Troubleshooting calls](https://support.microsoft.com/en-US/Windows/Apps/PhoneLink/troubleshooting-calls-in-the-Phone-Link)
- Clipboard one-way failure (Feb 2026) — [Microsoft Q&A](https://learn.microsoft.com/en-us/answers/questions/5792281/try-accessing-phone-clipboard-on-my-win11-laptop-v)
- Lock PC false-positive status; wallpaper sync "doesn't work well" — [Windows Latest](https://windowslatest.com/2025/07/29/windows-11s-new-android-integration-lets-you-control-pc-transfer-files-and-more-hands-on-demo)
- Photos tab removal: "making changes that no one asked for"; no video support — [PCWorld](https://www.pcworld.com/article/2965868/microsoft-is-removing-one-of-the-best-features-of-phone-link.html)
- Messaging: 30-day window, no delete, no group send, RCS Samsung-only, 2 MB RCS images — [Microsoft Support: messages](https://support.microsoft.com/en-gb/windows/apps/phonelink/send-and-receive-text-messages-from-your-pc); [Troubleshooting messages](https://support.microsoft.com/en-us/help/4539634/troubleshooting-for-messages-in-the-your-phone-app)
- OEM fragmentation: Apps/mirroring/clipboard/hotspot/drag-drop limited to preinstalled OEM builds — [Microsoft Support: Supported devices](https://support.microsoft.com/en-us/help/4551890/supported-devices-for-your-phone-experiences); Expanded screen hidden entirely if phone not on list — [Windows Latest](https://www.windowslatest.com/2026/01/07/windows-11s-almost-full-screen-android-apps-mirroring-now-available-for-everyone-via-phone-link-app-with-supported-phones)
- No multiple Android profiles / work-school accounts; one File Explorer device at a time — [Microsoft Support: requirements](https://support.microsoft.com/en-us/topic/phone-link-requirements-and-setup-cd2a1ee7-75a7-66a6-9d4e-bf22e735f9e3); [File Explorer page](https://support.microsoft.com/topic/setting-up-and-using-your-phone-in-file-explorer-45ee7712-622c-4a9c-b9aa-a77fb145635e)
- Positive 2026 counterpoint: Galaxy S23 setup smooth, mirroring low-latency, "Android integration felt like a proper extension" — [MakeUseOf](https://www.makeuseof.com/tried-microsofts-phone-link-again-2026-its-nothing-like-i-remember/)

### Inferences
- Design lessons for a Mac clone: (1) do not gate the session on a cloud account — pair locally (QR + mDNS/BLE) and work offline on LAN; (2) hold a foreground service with explicit battery-optimisation exemption guidance and auto-reconnect with exponential backoff; (3) keep full message history and allow delete/group send; (4) keep an in-app photo gallery with video; (5) expose explicit audio-device selection for calls; (6) make clipboard sync bidirectional and history-aware; (7) avoid OEM-only gating by using MediaProjection + ADB/Shizuku for mirroring/input on any phone.

### Gaps
- Reddit itself was not reachable through the search tool; complaint evidence comes from Microsoft Q&A, Tech Community and press, which quote Reddit second-hand.
