package dev.mcanlink.app.ui

import android.content.Intent
import android.net.Uri
import android.text.format.DateUtils
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowForward
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Call
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Email
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.graphics.drawable.toBitmap
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import dev.mcanlink.app.BuildConfig
import dev.mcanlink.app.net.ControlServer
import dev.mcanlink.app.net.DeviceIdentity
import dev.mcanlink.app.service.CompanionService
import dev.mcanlink.app.service.LinkState
import dev.mcanlink.app.settings.Feature
import dev.mcanlink.app.settings.PermissionKind
import dev.mcanlink.app.settings.Permissions
import dev.mcanlink.app.settings.SettingsStore
import dev.mcanlink.app.settings.TextKeys
import dev.mcanlink.app.features.HotspotFeature
import dev.mcanlink.app.features.settingsChanged
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.coroutines.launch

private val tealBrush = Brush.linearGradient(listOf(Peacock.Teal, Peacock.Blue))
private val featherBrush = Brush.linearGradient(listOf(Peacock.Feather, Peacock.Blue))
private val goldBrush = Brush.linearGradient(listOf(Peacock.GoldLight, Color(0xFFB8862F)))
private val orangeBrush = Peacock.actionBrush

private const val ISSUES_URL = "https://github.com/SriharshaShesham/McAnLink/issues"

// ---------------------------------------------------------------------------
// Settings home
// ---------------------------------------------------------------------------

@Composable
fun SettingsScreen(
    onBack: () -> Unit,
    onOpenMac: (String) -> Unit,
    onOpenNotifications: () -> Unit,
    onOpenPermissions: () -> Unit,
) {
    val context = LocalContext.current
    @Suppress("UNUSED_VARIABLE") val version by SettingsStore.version.collectAsState()
    val connectedId by LinkState.connectedMacId.collectAsState()
    val running by LinkState.serviceRunning.collectAsState()
    var resumeTick by remember { mutableIntStateOf(0) }
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) { resumeTick++ }

    val macs = SettingsStore.linkedMacs().sortedByDescending { it.lastSeen }
    val permissions = remember(resumeTick, version) { Permissions.all(context) }
    val missing = permissions.count { it.inThisBuild && !it.granted }
    val batteryOk = remember(resumeTick) { Permissions.isIgnoringBatteryOptimizations(context) }
    val phoneId = remember { runCatching { DeviceIdentity.get(context).deviceId }.getOrDefault("") }

    var showLinkHelp by remember { mutableStateOf(false) }
    var confirmUnlinkAll by remember { mutableStateOf(false) }
    var showLicences by remember { mutableStateOf(false) }
    var showHotspot by remember { mutableStateOf(false) }
    var showPowerMode by remember { mutableStateOf(false) }
    var updateStatus by remember { mutableStateOf("Updates come from GitHub releases") }
    val scope = androidx.compose.runtime.rememberCoroutineScope()

    LazyColumn(
        modifier = Modifier.fillMaxSize().padding(horizontal = 16.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        item { ScreenHeader("Settings", onBack) }

        // ---- Linked Macs
        item { SectionLabel("Linked Macs") }
        item {
            SettingsGroup {
                macs.forEachIndexed { i, mac ->
                    val isConnected = mac.id == connectedId
                    NavRow(
                        title = mac.displayName,
                        subtitle = if (isConnected) "Connected · Wi-Fi"
                        else "Last seen " + DateUtils.getRelativeTimeSpanString(mac.lastSeen),
                        subtitleColor = if (isConnected) Color(0xFF9FE6DC) else Peacock.Muted,
                        leading = { IconTile(Icons.Default.Share, if (isConnected) tealBrush else Brush.linearGradient(listOf(Peacock.SurfaceHigh, Peacock.SurfaceHigh))) },
                        onClick = { onOpenMac(mac.id) }
                    )
                    if (i < macs.lastIndex) RowDivider()
                }
                if (macs.isNotEmpty()) RowDivider()
                NavRow(
                    title = "Link a new Mac",
                    titleColor = Color(0xFFF3A25B),
                    leading = { IconTile(Icons.Default.Add, orangeBrush, tint = Peacock.OnOrange) },
                    showChevron = false,
                    onClick = { showLinkHelp = true }
                )
            }
        }

        // ---- Features
        item { SectionLabel("What your Mac can do") }
        item {
            SettingsGroup {
                NavRow(
                    title = "Notifications",
                    subtitle = if (SettingsStore.isEnabled(Feature.NOTIFICATIONS)) "On · choose apps and reply from the Mac" else "Off",
                    leading = { IconTile(Icons.Default.Notifications, orangeBrush, tint = Peacock.OnOrange) },
                    onClick = onOpenNotifications
                )
                FeatureRows(
                    listOf(
                        FeatureRow(Feature.MESSAGES, "Messages", "Read and send SMS and MMS", Icons.Default.Email, tealBrush),
                        FeatureRow(Feature.CALLS, "Calls", "Dial, answer and hang up from the Mac", Icons.Default.Call, featherBrush),
                        FeatureRow(Feature.PHOTOS, "Photos and files", "Recent photos, videos and Downloads", Icons.Default.Star, goldBrush, Peacock.OnOrange),
                        FeatureRow(Feature.CLIPBOARD, "Shared clipboard", "Mac to phone automatically · phone to Mac with one tap", Icons.Default.Edit, tealBrush),
                        FeatureRow(Feature.SCREEN, "Phone screen and control", "Asks each session · tap and type from the Mac", Icons.Default.PlayArrow, tealBrush),
                        FeatureRow(Feature.CONTINUE, "Continue on the other device", "Pick up web pages and links where you left off", Icons.AutoMirrored.Filled.ArrowForward, featherBrush),
                        FeatureRow(Feature.LIVE_UPDATES, "Live updates on the Mac", "Rides, deliveries and timers in the menu bar", Icons.Default.Refresh, orangeBrush, Peacock.OnOrange),
                        FeatureRow(Feature.INSERT, "Insert from phone", "Photo, document scan or sketch into the Mac", Icons.Default.Add, goldBrush, Peacock.OnOrange),
                        FeatureRow(Feature.FOCUS, "Focus sync", "Your Mac can turn Do Not Disturb on and off", Icons.Default.Lock, featherBrush),
                    )
                )
                if (Permissions.isDirectBuild && SettingsStore.isEnabled(Feature.CLIPBOARD)) {
                    RowDivider()
                    val controlOn = Permissions.isInputServiceEnabled(context)
                    val logsOn = dev.mcanlink.app.features.ClipboardLogWatch.isGranted(context)
                    ToggleRow(
                        title = "Always send what I copy to the Mac",
                        subtitle = when {
                            logsOn -> "Every copy goes to the Mac, keyboard shortcuts included"
                            controlOn -> "Sends each Copy you tap. For every copy, click Set up clipboard and codes in the Mac's Settings once"
                            else -> "Click Set up clipboard and codes in the Mac's Settings once (USB or wireless debugging), or turn on Control from the Mac"
                        },
                        checked = SettingsStore.autoSendClipboard,
                        onCheckedChange = { SettingsStore.autoSendClipboard = it }
                    )
                }
                RowDivider()
                val ssid = SettingsStore.text(TextKeys.HOTSPOT_SSID)
                ToggleRow(
                    title = "Hotspot sharing",
                    subtitle = if (ssid.isBlank()) "Add your hotspot name so the Mac can join in one click" else "Mac can join \"$ssid\"",
                    checked = SettingsStore.isEnabled(Feature.HOTSPOT),
                    onCheckedChange = { on ->
                        if (on && ssid.isBlank()) showHotspot = true
                        SettingsStore.setEnabled(Feature.HOTSPOT, on); settingsChanged(context)
                    },
                    leading = { IconTile(Icons.Default.Share, tealBrush) },
                )
                NavRow(title = "Hotspot name and password", subtitle = ssid.ifBlank { "Not set" }, onClick = { showHotspot = true })
            }
        }

        // ---- Connection
        item { SectionLabel("Connection") }
        item {
            SettingsGroup {
                ToggleRow(
                    title = "Start link when the phone starts",
                    subtitle = "Keeps the Mac linked after a restart",
                    checked = SettingsStore.startOnBoot,
                    onCheckedChange = { SettingsStore.startOnBoot = it }
                )
                RowDivider()
                ToggleRow(
                    title = "Keep the screen awake while mirroring",
                    subtitle = "Android stops screen sharing when the screen turns off, so it dims instead",
                    checked = SettingsStore.keepAwakeWhileMirroring,
                    onCheckedChange = { SettingsStore.keepAwakeWhileMirroring = it }
                )
                if (Permissions.isDirectBuild) {
                    RowDivider()
                    ToggleRow(
                        title = "Resume mirroring after unlock",
                        subtitle = "If the phone locks mid-session, accept the share prompt for you once unlocked. Needs control on",
                        checked = SettingsStore.autoResumeMirroring,
                        onCheckedChange = { SettingsStore.autoResumeMirroring = it }
                    )
                }
                RowDivider()
                NavRow(
                    title = "Stay linked with the screen off",
                    subtitle = if (batteryOk) "Battery is unrestricted" else "Battery optimisation is on",
                    subtitleColor = if (batteryOk) Color(0xFF9FE6DC) else Color(0xFFF3A25B),
                    trailing = { if (!batteryOk) Chip("Fix", Peacock.OnOrange, Peacock.Orange, Peacock.Orange) },
                    showChevron = batteryOk,
                    onClick = { context.startActivity(Permissions.batteryIntent(context)) }
                )
                RowDivider()
                ToggleRow(
                    title = "Link is on",
                    subtitle = if (running) "Advertising on this Wi-Fi network" else "Your Mac can't find this phone",
                    checked = running,
                    onCheckedChange = { if (it) CompanionService.start(context) else CompanionService.stop(context) }
                )
                RowDivider()
                ToggleRow(
                    title = "Let your Mac know when I'm near",
                    subtitle = "Bluetooth LE presence for auto-connect and lock-when-away",
                    checked = SettingsStore.isEnabled(Feature.PRESENCE),
                    onCheckedChange = { SettingsStore.setEnabled(Feature.PRESENCE, it); settingsChanged(context) }
                )
            }
        }

        // ---- Privacy & security
        item { SectionLabel("Privacy and security") }
        item {
            SettingsGroup {
                ToggleRow(
                    title = "Unlock Mac with this phone",
                    subtitle = "Fingerprint on the phone for every unlock · turn on in the Mac app too",
                    checked = SettingsStore.isEnabled(Feature.UNLOCK),
                    onCheckedChange = { SettingsStore.setEnabled(Feature.UNLOCK, it); settingsChanged(context) },
                    badge = { Chip("Power mode", Color(0xFFF3A25B), Color.Transparent, Peacock.Orange.copy(alpha = 0.6f)) }
                )
                RowDivider()
                Column(Modifier.padding(horizontal = 16.dp, vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text("This phone's security code", style = TitleStyle)
                    Text(
                        securityCode(phoneId),
                        color = Color(0xFFF2D594), fontFamily = FontFamily.Monospace, fontSize = 14.sp, letterSpacing = 0.8.sp
                    )
                    Text("Matches this phone's code in McAnLink on the Mac", style = SubtitleStyle)
                }
            }
        }

        // ---- Setup
        item { SectionLabel("Setup") }
        item {
            SettingsGroup {
                NavRow(
                    title = "Permissions",
                    subtitle = "${permissions.count { it.granted }} of ${permissions.count { it.inThisBuild }} allowed",
                    trailing = {
                        if (missing > 0) Chip("$missing to review", Color(0xFFF8C99A), Peacock.Orange.copy(alpha = 0.16f), Peacock.Orange.copy(alpha = 0.55f))
                        else AllowedPill()
                    },
                    onClick = onOpenPermissions
                )
                RowDivider()
                NavRow(
                    title = "Power mode",
                    subtitle = "Full control, app windows, camera and automatic clipboard via wireless debugging",
                    onClick = { showPowerMode = true }
                )
            }
        }

        // ---- About
        item { SectionLabel("About") }
        item {
            SettingsGroup {
                NavRow(
                    title = "McAnLink ${BuildConfig.VERSION_NAME}",
                    subtitle = "Protocol v1 · ${BuildConfig.FLAVOR} build",
                    leading = { FeatherEye(Modifier.size(width = 24.dp, height = 29.dp)) },
                    showChevron = false,
                    onClick = {}
                )
                if (dev.mcanlink.app.update.UpdateChecker.enabled) {
                    RowDivider()
                    var nightly by remember { mutableStateOf(SettingsStore.nightlyUpdates) }
                    ToggleRow(
                        title = "Nightly builds",
                        subtitle = if (nightly) "Offers every new build, not only releases" else "Only releases. Turn on to get every new build",
                        checked = nightly,
                        onCheckedChange = {
                            nightly = it
                            SettingsStore.nightlyUpdates = it
                            scope.launch { dev.mcanlink.app.update.UpdateChecker.check(context) }
                        }
                    )
                    RowDivider()
                    NavRow(
                        title = "Check for updates",
                        subtitle = updateStatus,
                        onClick = {
                            updateStatus = "Checking…"
                            scope.launch {
                                updateStatus = when (val r = dev.mcanlink.app.update.UpdateChecker.check(context)) {
                                    is dev.mcanlink.app.update.UpdateChecker.Result.Newer -> "Version ${r.info.version} is available"
                                    dev.mcanlink.app.update.UpdateChecker.Result.UpToDate -> "You have the latest version"
                                    is dev.mcanlink.app.update.UpdateChecker.Result.Failed -> r.message
                                }
                            }
                        }
                    )
                }
                RowDivider()
                NavRow(title = "Help and feedback", onClick = {
                    context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(ISSUES_URL)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                })
                RowDivider()
                NavRow(title = "Open-source licences", onClick = { showLicences = true })
            }
        }

        item {
            Spacer(Modifier.height(10.dp))
            OutlineButton(
                "Unlink all Macs", Modifier.fillMaxWidth(), destructive = true,
                onClick = { confirmUnlinkAll = true }
            )
            Spacer(Modifier.height(28.dp))
        }
    }

    if (showLinkHelp) {
        PeacockDialog(
            title = "Link a new Mac",
            body = "1. Install McAnLink on the Mac and open it.\n2. Keep this phone on the same Wi-Fi with the link on.\n3. On the Mac, click the phone icon in the menu bar and choose this phone.",
            confirm = if (running) "Done" else "Turn link on",
            onConfirm = { if (!running) CompanionService.start(context); showLinkHelp = false },
            onDismiss = { showLinkHelp = false }
        )
    }
    if (confirmUnlinkAll) {
        PeacockDialog(
            title = "Unlink all Macs?",
            body = "Every Mac is forgotten and disconnected. You can link them again from the Mac.",
            confirm = "Unlink all",
            destructive = true,
            onConfirm = {
                SettingsStore.removeAllMacs()
                LinkState.disconnectRequests.tryEmit(ControlServer.ALL)
                confirmUnlinkAll = false
            },
            onDismiss = { confirmUnlinkAll = false }
        )
    }
    if (showHotspot) HotspotDialog(onDone = { showHotspot = false; HotspotFeature.offerToAll(context) })
    if (showPowerMode) {
        PeacockDialog(
            title = "Power mode",
            body = "Power mode uses Android's wireless debugging so the Mac can fully control this phone, open apps in their own windows, show the camera and sync the clipboard automatically.\n\n1. Turn on Developer options › Wireless debugging (or plug in a USB cable with USB debugging on).\n2. On the Mac, open McAnLink › Phone screen › Power mode and follow the steps.\n\nYou can turn wireless debugging off at any time to end it.",
            confirm = "Open developer settings",
            onConfirm = {
                showPowerMode = false
                context.startActivity(Intent(android.provider.Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            },
            onDismiss = { showPowerMode = false }
        )
    }
    if (showLicences) {
        PeacockDialog(
            title = "Open-source licences",
            body = "McAnLink uses AndroidX, Jetpack Compose, Material 3, Kotlin coroutines and the ML Kit document scanner, all under the Apache License 2.0. Power mode on the Mac uses scrcpy (Apache License 2.0).",
            confirm = "Close",
            onConfirm = { showLicences = false },
            onDismiss = { showLicences = false },
            showCancel = false
        )
    }
}

private data class FeatureRow(
    val feature: Feature,
    val title: String,
    val subtitle: String,
    val icon: androidx.compose.ui.graphics.vector.ImageVector,
    val brush: Brush,
    val tint: Color = Peacock.Ivory,
)

@Composable
private fun FeatureRows(rows: List<FeatureRow>) {
    val context = LocalContext.current
    rows.forEach { row ->
        RowDivider()
        ToggleRow(
            title = row.title,
            subtitle = row.subtitle,
            checked = SettingsStore.isEnabled(row.feature),
            onCheckedChange = { SettingsStore.setEnabled(row.feature, it); settingsChanged(context) },
            enabled = row.feature.built,
            leading = { IconTile(row.icon, row.brush, row.tint) },
            badge = if (row.feature.built) null else ({ SoonChip() }),
        )
    }
}

// ---------------------------------------------------------------------------
// Linked Mac detail
// ---------------------------------------------------------------------------

@Composable
fun LinkedMacScreen(macId: String, onBack: () -> Unit) {
    @Suppress("UNUSED_VARIABLE") val version by SettingsStore.version.collectAsState()
    val connectedId by LinkState.connectedMacId.collectAsState()
    val mac = SettingsStore.linkedMacs().firstOrNull { it.id == macId }
    var renaming by remember { mutableStateOf(false) }
    var confirmUnlink by remember { mutableStateOf(false) }

    if (mac == null) {
        LaunchedEffect(Unit) { onBack() }
        return
    }
    val isConnected = mac.id == connectedId

    LazyColumn(
        modifier = Modifier.fillMaxSize().padding(horizontal = 16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item { ScreenHeader("Linked Mac", onBack) }
        item {
            Column(
                Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(22.dp))
                    .background(Peacock.heroBrush)
                    .border(1.dp, Peacock.Gold.copy(alpha = 0.55f), RoundedCornerShape(22.dp))
                    .padding(18.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text(if (isConnected) "CONNECTED" else "NOT CONNECTED", style = EyebrowStyle.copy(color = Color(0xFFF2D594)))
                Text(mac.displayName, style = DisplayStyle.copy(fontSize = 26.sp))
                if (mac.alias != null && mac.alias != mac.name) Text(mac.name, style = SubtitleStyle.copy(color = Color(0xFFD6EEF0)))
            }
        }
        item {
            SettingsGroup {
                InfoRow("Linked since", DateUtils.formatDateTime(null, mac.linkedSince, DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_SHOW_YEAR))
                RowDivider()
                InfoRow("Last connected", if (isConnected) "Now" else DateUtils.getRelativeTimeSpanString(mac.lastSeen).toString())
                RowDivider()
                Column(Modifier.padding(horizontal = 16.dp, vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text("Mac security code", style = SubtitleStyle.copy(fontSize = 15.sp))
                    Text(securityCode(mac.id), color = Color(0xFFF2D594), fontFamily = FontFamily.Monospace, fontSize = 14.sp, letterSpacing = 0.8.sp)
                }
            }
        }
        item { SectionLabel("This Mac can see") }
        item {
            SettingsGroup {
                ToggleRow(
                    title = "Notifications",
                    subtitle = null,
                    checked = mac.shareNotifications,
                    onCheckedChange = { SettingsStore.setMacShareNotifications(mac.id, it) }
                )
                RowDivider()
                Text(
                    "Messages, calls, photos and clipboard follow the switches in Settings for every linked Mac.",
                    style = SubtitleStyle, modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp)
                )
            }
        }
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.padding(top = 8.dp, bottom = 28.dp)) {
                OutlineButton("Rename", Modifier.weight(1f), onClick = { renaming = true })
                OutlineButton("Unlink this Mac", Modifier.weight(1f), destructive = true, onClick = { confirmUnlink = true })
            }
        }
    }

    if (renaming) {
        var text by remember { mutableStateOf(mac.displayName) }
        AlertDialog(
            onDismissRequest = { renaming = false },
            containerColor = Peacock.Surface,
            title = { Text("Rename Mac", style = DisplayStyle.copy(fontSize = 22.sp)) },
            text = {
                OutlinedTextField(
                    value = text, onValueChange = { text = it }, singleLine = true,
                    colors = peacockFieldColors()
                )
            },
            confirmButton = { PrimaryButton("Save", compact = true) { SettingsStore.renameMac(mac.id, text); renaming = false } },
            dismissButton = { TextButton(onClick = { renaming = false }) { Text("Cancel", color = Peacock.GoldLight) } }
        )
    }
    if (confirmUnlink) {
        PeacockDialog(
            title = "Unlink ${mac.displayName}?",
            body = "This Mac is forgotten and disconnected. You can link it again from the Mac.",
            confirm = "Unlink",
            destructive = true,
            onConfirm = {
                SettingsStore.removeMac(mac.id)
                LinkState.disconnectRequests.tryEmit(mac.id)
                confirmUnlink = false
            },
            onDismiss = { confirmUnlink = false }
        )
    }
}

// ---------------------------------------------------------------------------
// Per-app notifications
// ---------------------------------------------------------------------------

private data class AppEntry(val packageName: String, val label: String, val icon: ImageBitmap?)

@Composable
fun AppNotificationsScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    @Suppress("UNUSED_VARIABLE") val version by SettingsStore.version.collectAsState()
    var apps by remember { mutableStateOf<List<AppEntry>?>(null) }
    var query by remember { mutableStateOf("") }

    LaunchedEffect(Unit) {
        apps = withContext(Dispatchers.IO) {
            val pm = context.packageManager
            val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
            pm.queryIntentActivities(intent, 0)
                .distinctBy { it.activityInfo.packageName }
                .filter { it.activityInfo.packageName != context.packageName }
                .map { info ->
                    val icon = runCatching { info.loadIcon(pm).toBitmap(96, 96).asImageBitmap() }.getOrNull()
                    AppEntry(info.activityInfo.packageName, info.loadLabel(pm).toString(), icon)
                }
                .sortedBy { it.label.lowercase() }
        }
    }

    val enabledAll = SettingsStore.isEnabled(Feature.NOTIFICATIONS)
    val list = apps.orEmpty().filter { query.isBlank() || it.label.contains(query, ignoreCase = true) }
    val onCount = apps.orEmpty().count { !SettingsStore.isAppMuted(it.packageName) }

    LazyColumn(
        modifier = Modifier.fillMaxSize().padding(horizontal = 16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        item { ScreenHeader("Notifications", onBack) }
        item {
            Box(
                Modifier
                    .clip(RoundedCornerShape(20.dp))
                    .background(Brush.linearGradient(listOf(Peacock.Orange.copy(alpha = 0.22f), Peacock.Gold.copy(alpha = 0.08f))))
                    .border(1.dp, Peacock.Orange.copy(alpha = 0.55f), RoundedCornerShape(20.dp))
            ) {
                ToggleRow(
                    title = "Show phone notifications on the Mac",
                    subtitle = "Reply and dismiss from the Mac",
                    subtitleColor = Color(0xFFF8D5B0),
                    checked = enabledAll,
                    onCheckedChange = { SettingsStore.setEnabled(Feature.NOTIFICATIONS, it) }
                )
            }
        }
        item {
            OutlinedTextField(
                value = query, onValueChange = { query = it },
                placeholder = { Text("Search apps", color = Color(0xFF8FA3B5)) },
                leadingIcon = { Icon(Icons.Default.Search, contentDescription = null, tint = Peacock.Muted) },
                singleLine = true, shape = RoundedCornerShape(14.dp),
                colors = peacockFieldColors(),
                modifier = Modifier.fillMaxWidth()
            )
        }
        item {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                SectionLabel(if (apps == null) "Loading apps" else "$onCount of ${apps!!.size} apps")
                TextButton(onClick = { SettingsStore.unmuteAllApps() }) { Text("Turn all on", color = Color(0xFFF3A25B)) }
            }
        }
        item {
            SettingsGroup {
                list.forEachIndexed { i, app ->
                    ToggleRow(
                        title = app.label,
                        subtitle = null,
                        checked = !SettingsStore.isAppMuted(app.packageName),
                        onCheckedChange = { on -> SettingsStore.setAppMuted(app.packageName, !on) },
                        enabled = enabledAll,
                        leading = {
                            if (app.icon != null) Image(app.icon, contentDescription = null, modifier = Modifier.size(34.dp).clip(RoundedCornerShape(10.dp)))
                            else IconTile(Icons.Default.Notifications, tealBrush)
                        }
                    )
                    if (i < list.lastIndex) RowDivider()
                }
            }
        }
        item {
            Row(
                Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(16.dp))
                    .background(Peacock.Teal.copy(alpha = 0.14f))
                    .border(1.dp, Peacock.Teal.copy(alpha = 0.5f), RoundedCornerShape(16.dp))
                    .padding(14.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Icon(Icons.Default.Lock, contentDescription = null, tint = Color(0xFF5FD3C4), modifier = Modifier.size(18.dp))
                Text("Android hides one-time codes from companion apps, so those always stay on the phone.", style = SubtitleStyle.copy(color = Color(0xFFD6EEF0)))
            }
            Spacer(Modifier.height(28.dp))
        }
    }
}

// ---------------------------------------------------------------------------
// Permissions
// ---------------------------------------------------------------------------

@Composable
fun PermissionsScreen(onBack: () -> Unit, openControlGuide: Boolean = false, onGuideShown: () -> Unit = {}) {
    val context = LocalContext.current
    var tick by remember { mutableIntStateOf(0) }
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) { tick++ }
    val items = remember(tick) { Permissions.all(context) }
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { tick++ }
    var restrictedFor by remember { mutableStateOf<PermissionKind?>(null) }
    LaunchedEffect(openControlGuide) {
        if (!openControlGuide) return@LaunchedEffect
        onGuideShown()
        if (Permissions.isInputServiceEnabled(context)) return@LaunchedEffect
        if (Permissions.restrictedSettingsBlocked(context)) restrictedFor = PermissionKind.CONTROL
        else context.startActivity(Permissions.settingsIntent(context, PermissionKind.CONTROL))
    }

    restrictedFor?.let { kind ->
        RestrictedSettingsDialog(
            onOpenAppInfo = { context.startActivity(Permissions.appInfoIntent(context)) },
            onContinue = { restrictedFor = null; context.startActivity(Permissions.settingsIntent(context, kind)) },
            onDismiss = { restrictedFor = null },
        )
    }

    LazyColumn(
        modifier = Modifier.fillMaxSize().padding(horizontal = 16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item { ScreenHeader("Permissions", onBack) }
        item {
            Text(
                "Each feature needs Android's permission. Nothing is shared with a Mac until you allow it here and turn the feature on.",
                style = SubtitleStyle.copy(color = Color(0xFFC9D4DE), fontSize = 14.sp, lineHeight = 20.sp),
                modifier = Modifier.padding(horizontal = 6.dp)
            )
        }
        item {
            SettingsGroup {
                items.forEachIndexed { i, p ->
                    Row(
                        Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Text(p.title, style = TitleStyle)
                            Text(p.purpose, style = SubtitleStyle.copy(fontSize = 12.sp))
                        }
                        when {
                            !p.inThisBuild -> Chip("Direct build", Peacock.Muted, Peacock.SurfaceHigh, Peacock.Gold.copy(alpha = 0.3f))
                            p.granted -> AllowedPill()
                            else -> PrimaryButton(if (p.kind == PermissionKind.BATTERY) "Fix" else "Allow", compact = true) {
                                when {
                                    p.runtime.isNotEmpty() -> launcher.launch(p.runtime.toTypedArray())
                                    Permissions.isRestrictedKind(p.kind) && Permissions.restrictedSettingsBlocked(context) -> restrictedFor = p.kind
                                    else -> context.startActivity(Permissions.settingsIntent(context, p.kind))
                                }
                            }
                        }
                    }
                    if (i < items.lastIndex) RowDivider()
                }
            }
        }
        item {
            NavRow(
                title = "Open App info",
                subtitle = "If a permission won't turn on, tap Allow restricted settings there first",
                leading = { IconTile(Icons.Default.Info, goldBrush, Peacock.OnOrange) },
                onClick = { context.startActivity(Permissions.appInfoIntent(context)) }
            )
            Spacer(Modifier.height(28.dp))
        }
    }
}

/**
 * Steps for Android's "App was denied access" block on sideloaded apps. The
 * ⋮ › Allow restricted settings item only appears after one denied attempt,
 * so "Try it now" is offered too.
 */
@Composable
private fun RestrictedSettingsDialog(onOpenAppInfo: () -> Unit, onContinue: () -> Unit, onDismiss: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = Peacock.Surface,
        title = { Text("Allow restricted settings", style = DisplayStyle.copy(fontSize = 22.sp)) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("Android blocks this switch for apps installed outside an app store until you allow it once.",
                    style = TitleStyle.copy(color = Color(0xFFC9D4DE), fontSize = 15.sp))
                listOf(
                    "Tap Open App info below.",
                    "Tap ⋮ at the top right, then Allow restricted settings, and confirm with your fingerprint or PIN.",
                    "Come back and tap I've done this, then turn on McAnLink.",
                ).forEachIndexed { i, step ->
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text("${i + 1}.", style = TitleStyle.copy(color = Peacock.GoldLight, fontSize = 15.sp))
                        Text(step, style = TitleStyle.copy(color = Color(0xFFC9D4DE), fontSize = 15.sp))
                    }
                }
                Text("If ⋮ has no such item, tap I've done this, try to turn McAnLink on once, close the \"denied\" message, then go back to App info.",
                    style = SubtitleStyle.copy(fontSize = 12.sp))
            }
        },
        confirmButton = { PrimaryButton("Open App info", compact = true, onClick = onOpenAppInfo) },
        dismissButton = { TextButton(onClick = onContinue) { Text("I've done this", color = Peacock.GoldLight) } }
    )
}

// ---------------------------------------------------------------------------
// Shared bits
// ---------------------------------------------------------------------------

@Composable
private fun peacockFieldColors() = OutlinedTextFieldDefaults.colors(
    focusedTextColor = Peacock.Ivory,
    unfocusedTextColor = Peacock.Ivory,
    focusedBorderColor = Peacock.Orange,
    unfocusedBorderColor = Peacock.Gold.copy(alpha = 0.35f),
    cursorColor = Peacock.Orange,
    focusedContainerColor = Peacock.Ivory.copy(alpha = 0.06f),
    unfocusedContainerColor = Peacock.Ivory.copy(alpha = 0.06f),
)

@Composable
fun PeacockDialog(
    title: String,
    body: String,
    confirm: String,
    onConfirm: () -> Unit,
    onDismiss: () -> Unit,
    destructive: Boolean = false,
    showCancel: Boolean = true,
) {
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = Peacock.Surface,
        title = { Text(title, style = DisplayStyle.copy(fontSize = 22.sp)) },
        text = { Text(body, style = TitleStyle.copy(color = Color(0xFFC9D4DE), fontSize = 15.sp)) },
        confirmButton = {
            if (destructive) TextButton(onClick = onConfirm) { Text(confirm, color = Color(0xFFF3A25B)) }
            else PrimaryButton(confirm, compact = true, onClick = onConfirm)
        },
        dismissButton = if (showCancel) ({ TextButton(onClick = onDismiss) { Text("Cancel", color = Peacock.GoldLight) } }) else null
    )
}

/** The feather-eye motif: nested ellipses of green, gold, teal and deep blue. */
@Composable
fun FeatherEye(modifier: Modifier = Modifier) {
    androidx.compose.foundation.Canvas(modifier) {
        val w = size.width
        val h = size.height
        fun eye(scale: Float, dy: Float, color: Color) {
            val ew = w * scale
            val eh = h * scale
            drawOval(color, topLeft = androidx.compose.ui.geometry.Offset((w - ew) / 2, (h - eh) / 2 + dy * h), size = androidx.compose.ui.geometry.Size(ew, eh))
        }
        eye(1f, 0f, Peacock.Feather)
        eye(0.74f, 0.03f, Peacock.Gold)
        eye(0.53f, 0.06f, Peacock.Teal)
        eye(0.34f, 0.09f, Peacock.Blue)
    }
}


@Composable
private fun HotspotDialog(onDone: () -> Unit) {
    var ssid by remember { mutableStateOf(SettingsStore.text(TextKeys.HOTSPOT_SSID)) }
    var pass by remember { mutableStateOf(SettingsStore.text(TextKeys.HOTSPOT_PASS)) }
    AlertDialog(
        onDismissRequest = onDone,
        containerColor = Peacock.Surface,
        title = { Text("Your hotspot", style = DisplayStyle.copy(fontSize = 22.sp)) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("Android doesn't let apps read the hotspot password, so enter what's under Settings › Hotspot. It's sent only to your linked Macs over the encrypted link.", style = SubtitleStyle)
                OutlinedTextField(ssid, { ssid = it }, label = { Text("Hotspot name") }, singleLine = true, colors = peacockFieldColors())
                OutlinedTextField(pass, { pass = it }, label = { Text("Password") }, singleLine = true, colors = peacockFieldColors(),
                    visualTransformation = androidx.compose.ui.text.input.PasswordVisualTransformation())
            }
        },
        confirmButton = {
            PrimaryButton("Save", compact = true) {
                SettingsStore.setText(TextKeys.HOTSPOT_SSID, ssid.trim())
                SettingsStore.setText(TextKeys.HOTSPOT_PASS, pass)
                onDone()
            }
        },
        dismissButton = { TextButton(onClick = onDone) { Text("Cancel", color = Peacock.GoldLight) } }
    )
}
