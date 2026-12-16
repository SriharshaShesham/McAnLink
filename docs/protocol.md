# McAnLink protocol (v1)

The phone is the server (TLS on TCP port 47123, Bonjour `_mcanlink._tcp`);
the Mac is the client. Every frame is a 4-byte big-endian length followed by a
UTF-8 JSON object `{protocol_version, id, reply_to, <type>: {...}}`. JSON was
kept inside TLS on purpose (debuggable, fast enough); `proto/mcanlink.proto`
documents the shapes.

## Connection and trust

1. **TLS 1.2+** with the phone's Android Keystore P-256 certificate. The Mac
   pins it: `device_id = base64url(SHA-256(SPKI))[0:22]` must equal the paired
   id. Unpaired phones are accepted only for pairing.
2. Mac → `hello {device_id, device_name, kind: "MAC", public_key, channel}`.
   The phone checks `device_id` is the hash of `public_key`.
3. Phone → `hello` (its own) and `auth_challenge {nonce, paired}`.
4. Mac → `auth_response {signature}`: ECDSA P-256 / SHA-256 over
   `"mcanlink-auth-v1" ‖ nonce ‖ phoneSPKI ‖ macSPKI`.
5. Unpaired: both sides show `PairingCode` (SHA-256 of the sorted keys and the
   nonce, mod 10⁶). The Mac sends `pair_confirm` (or `pair_cancel`); the phone
   asks the person and answers `pair_result {accepted, adv_key}`.
6. Phone → `auth_ok`, `capabilities {features}`, `phone_status`, active
   notifications. Nothing else is parsed before this point.

A second connection with `channel: "screen"` carries the screen stream as
binary packets after step 4: 1 byte kind (1 = H.264 SPS/PPS, 2 = frame,
3 = JSON `{width, height}`), 4-byte length, payload. Only paired Macs may open it.

## Messages

| Direction | Type | Purpose |
| --- | --- | --- |
| Mac → phone | `ping` / phone → `pong` | Keep-alive every 10 s (phone drops silent sessions after 60 s) |
| phone → Mac | `phone_status` | Battery, charging, network, signal, DND, ringer, now playing |
| Mac → phone | `status_request`, `media_control {action}`, `set_dnd {on}`, `find_phone {ring}` | Status and controls |
| phone → Mac | `notification_posted`, `notification_removed` | Mirrored notifications with icon and actions |
| Mac → phone | `notification_action {key, dismiss \| action_index, reply_text}` | Dismiss, act, reply |
| phone → Mac | `live_update`, `live_update_ended` | Ongoing progress notifications |
| both | `clipboard_set {text}` | Clipboard |
| Mac → phone | `clipboard_mode {to_phone, to_mac}` | Which way to share, sent after auth and on change. The phone drops `clipboard_set` from the Mac when `to_phone` is false and stops sending its copies when `to_mac` is false |
| both | `file_offer`, `file_accept`, `file_chunk {data, last}`, `file_done`, `file_error`, `file_cancel` | Files (192 KiB base64 chunks; `purpose`: share, photo, insert, file, drag). From the Mac, `dest: "photos"` saves pictures and videos to the gallery and `dest: "folder"` + `dest_dir` saves into that shared-storage folder (All files access; otherwise Download/McAnLink). `file_accept` and `file_done` carry `saved_to` |
| Mac → phone | `photos_list_request {limit}` / `photos_list`, `photo_fetch {media_id, purpose?, request_id?}` | Recent photos and videos (items carry `kind: "image"\|"video"` and, for videos, `duration_ms`); `purpose: "drag"` for a drag to Finder or `"preview"` for the preview pane (sent on separate phone threads), echoed with `request_id` |
| Mac → phone | `photos_delete {media_ids[]}` / phone → `photos_deleted {deleted[], failed[], pending[], cancelled?}` | Needs `DELETE`. Items Android won't let the app delete go to its own confirmation on the phone (`pending`); a second `photos_deleted` follows when it's answered |
| both | `handoff_activity {url, title, source_app}` | Continue a page on the other device |
| Mac → phone | `sms_conversations_request`, `sms_thread_request {thread_id}`, `sms_send {addresses, body}` | SMS (direct build) |
| phone → Mac | `sms_conversations`, `sms_thread`, `sms_sent`, `sms_changed` | SMS data and change hint |
| Mac → phone | `call_log_request`, `call_dial {number}`, `call_answer`, `call_end` | Calls (direct build) |
| phone → Mac | `call_log`, `call_state {state, number, name}` | Call data |
| phone → Mac | `hotspot_offer {ssid, passphrase}` / Mac → `hotspot_enable_request` | Hotspot |
| Mac → phone | `insert_request {request_id, kind}` / phone → `insert_result` | Insert from phone |
| Mac → phone | `screen_start {max_size, bitrate_kbps, resume_only?}`, `screen_stop` / phone → `screen_state {active, display_on, width, height, paused?, message?}` | Screen sharing. The phone shows the share prompt only for a `screen_start` without `resume_only` (the person clicked on the Mac); `resume_only` rejoins a running share after a reconnect. Survives the display going off; `paused` means Android ended sharing at lock, and sharing resumes only by auto-accept (opt-in) or a new click on the Mac |
| Mac → phone | `input_event {touch \| scroll \| text \| key \| system_button}` | Remote control. Any input wakes a sleeping phone; `system_button` 1 Back, 2 Home, 3 Recents, 4 shade, 5 lock, 6 wake only |
| Mac → phone | `files_list_request {path}` / phone → `files_list {path, items[{name, dir, size, modified_ms}], error?}` | Browse shared storage (direct build, All files access). `error`: `no_access`, `not_in_build`, `not_found`. Paths are relative and can't leave shared storage |
| Mac → phone | `phone_file_fetch {path, purpose?, request_id?}` | Phone sends that file as a `file_offer` + `file_chunk`s with `purpose: "file"` (or the given purpose and `request_id`) |
| Mac → phone | `files_delete {paths[]}` / phone → `files_deleted {deleted[], failed[]}` | Needs `DELETE` and All files access. Folders are deleted with what's inside; deleted files are rescanned so the gallery forgets them |
| Mac → phone | `open_files_setup` | Phone opens the All files access switch |
| Mac → phone | `open_control_setup` | Phone shows the steps to turn on its accessibility service (capability `INPUT` is sent only once it is on) |
| Mac → phone | `apps_list_request` / phone → `apps_list {apps: [{package_name, label, version, installed_at, updated_at, system, can_uninstall, last_used?, foreground_ms_30d?, size_bytes?}], usage_access}` then `apps_icons {icons: {package: png_base64}}` in batches of 30 | Apps manager. Usage fields appear only with Usage access. Icons travel separately because one frame with every icon passed the 1 MiB cap |
| Mac → phone | `contacts_request` / phone → `contacts {permission, contacts: [{id, name, starred, numbers: [{number, label}], emails}]}` then `contact_photos {photos: {id: png_base64}}` in batches of 40 | Contacts screen; `permission: false` when Contacts isn't allowed |
| Mac → phone | `permissions_request` / phone → `permissions {items: [{kind, title, purpose, granted}]}` (also sent on connect and after a choice); `permission_prompt {kind}` | Optional permissions: the phone shows Android's dialog or Settings screen. Skipping is remembered on the Mac only |
| Mac → phone | `adb_wifi_request`, `adb_wifi_keep {on}` / phone → `adb_wifi_state {manageable, on, keep_on}` (also on connect) | Keeps wireless debugging on while linked, after the Mac granted WRITE_SECURE_SETTINGS over USB. The Mac then finds `_adb-tls-connect._tcp` over mDNS and connects; its USB-allowed adb key is accepted without pairing |
| Mac → phone | `app_launch {package_name}`, `app_uninstall {packages}`, `open_usage_setup` / phone → `app_uninstall_result {package_name, ok, remaining, message?}` | Uninstalls run one at a time behind Android's confirmation; with exactly one adb device the Mac uninstalls over adb instead |
| Mac → phone | `unlock_register_request` / phone → `unlock_key`; `unlock_challenge` / `unlock_response` | Unlock with phone |
| phone → Mac | `error {code, message}` | Failures |

Unlock signatures cover `"mcanlink-unlock-v1" ‖ nonce ‖ purpose ‖ expires_at_ms (8 bytes BE)`
with a separate biometric-bound Keystore key.

Bluetooth presence: the phone advertises service data under UUID
`8F3A6C1E-7B2D-4E5F-9A10-6D61636E6472` holding the first 8 bytes of
`HMAC-SHA256(adv_key, epoch)` with a 5-minute epoch. Shared test vector:
key bytes 0…31, epoch 5 900 000 → `6c68ed40493b7f60`.
