package dev.mcanlink.app

import android.Manifest
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import dev.mcanlink.app.net.NotificationAccess
import dev.mcanlink.app.pairing.PairingManager
import dev.mcanlink.app.ui.PairingScreen
import dev.mcanlink.app.ui.UpdatePrompt
import dev.mcanlink.app.features.settingsChanged
import dev.mcanlink.app.service.CompanionService
import dev.mcanlink.app.service.LinkState
import dev.mcanlink.app.settings.Feature
import dev.mcanlink.app.settings.Permissions
import dev.mcanlink.app.settings.SettingsStore
import dev.mcanlink.app.ui.AppNotificationsScreen
import dev.mcanlink.app.ui.Chip
import dev.mcanlink.app.ui.DisplayStyle
import dev.mcanlink.app.ui.EyebrowStyle
import dev.mcanlink.app.ui.FeatherEye
import dev.mcanlink.app.ui.LinkedMacScreen
import dev.mcanlink.app.ui.McAnLinkTheme
import dev.mcanlink.app.ui.NavRow
import dev.mcanlink.app.ui.OutlineButton
import dev.mcanlink.app.ui.Peacock
import dev.mcanlink.app.ui.PermissionsScreen
import dev.mcanlink.app.ui.PrimaryButton
import dev.mcanlink.app.ui.RowDivider
import dev.mcanlink.app.ui.SectionLabel
import dev.mcanlink.app.ui.SettingsGroup
import dev.mcanlink.app.ui.SettingsScreen
import dev.mcanlink.app.ui.SubtitleStyle
import dev.mcanlink.app.ui.ToggleRow

class MainActivity : ComponentActivity() {
    companion object {
        const val EXTRA_OPEN = "open"
    }

    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        intent.getStringExtra(EXTRA_OPEN)?.let { LinkState.openRequest.value = it }
    }

    override fun onResume() {
        super.onResume()
        // Log access is only approved while we're in front, so start it here.
        dev.mcanlink.app.features.ClipboardLogWatch.start(applicationContext)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        intent?.getStringExtra(EXTRA_OPEN)?.let { LinkState.openRequest.value = it }
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        setContent {
            McAnLinkTheme {
                Box(
                    Modifier
                        .fillMaxSize()
                        .background(Peacock.groundBrush)
                ) {
                    AppNavigation(Modifier.safeDrawingPadding())
                }
            }
        }
    }
}

/** Screen keys for a tiny back stack; "mac:<id>" opens a linked Mac. */
@Composable
private fun AppNavigation(modifier: Modifier) {
    var stack by rememberSaveable { mutableStateOf(listOf("home")) }
    fun push(key: String) { stack = stack + key }
    fun pop() { if (stack.size > 1) stack = stack.dropLast(1) }
    BackHandler(enabled = stack.size > 1) { pop() }

    val openRequest by LinkState.openRequest.collectAsState()
    var controlGuide by remember { mutableStateOf(false) }
    LaunchedEffect(openRequest) {
        if (openRequest == "control_setup") {
            LinkState.openRequest.value = null
            if (stack.last() != "permissions") push("permissions")
            controlGuide = true
        }
    }

    val pairing by PairingManager.pending.collectAsState()
    UpdatePrompt()
    Box(modifier) {
        val request = pairing
        if (request != null) {
            PairingScreen(request)
            return@Box
        }
        val top = stack.last()
        when {
            top == "home" -> HomeScreen(onOpenSettings = { push("settings") }, onOpenPermissions = { push("permissions") })
            top == "settings" -> SettingsScreen(
                onBack = ::pop,
                onOpenMac = { push("mac:$it") },
                onOpenNotifications = { push("notifications") },
                onOpenPermissions = { push("permissions") },
            )
            top == "notifications" -> AppNotificationsScreen(onBack = ::pop)
            top == "permissions" -> PermissionsScreen(onBack = ::pop, openControlGuide = controlGuide, onGuideShown = { controlGuide = false })
            top.startsWith("mac:") -> LinkedMacScreen(macId = top.removePrefix("mac:"), onBack = ::pop)
        }
    }
}

@Composable
private fun HomeScreen(onOpenSettings: () -> Unit, onOpenPermissions: () -> Unit) {
    val context = LocalContext.current
    val running by LinkState.serviceRunning.collectAsState()
    val port by LinkState.listeningPort.collectAsState()
    val mac by LinkState.connectedMacName.collectAsState()
    @Suppress("UNUSED_VARIABLE") val version by SettingsStore.version.collectAsState()

    val notificationPermission = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { /* the service notification is low importance; denial only hides it */ }

    LaunchedEffect(Unit) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            notificationPermission.launch(Manifest.permission.POST_NOTIFICATIONS)
        }
    }

    val notificationAccess = remember(version, running) { NotificationAccess.isGranted(context) }
    val batteryOk = remember(version, running) { Permissions.isIgnoringBatteryOptimizations(context) }

    Column(
        modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            FeatherEye(Modifier.size(width = 26.dp, height = 31.dp))
            Spacer(Modifier.size(10.dp))
            Text("McAnLink", style = DisplayStyle.copy(fontSize = 28.sp), modifier = Modifier.weight(1f))
            IconButton(onClick = onOpenSettings) {
                Icon(Icons.Default.Settings, contentDescription = "Settings", tint = Peacock.GoldLight)
            }
        }

        // Hero: link status on a peacock gradient with a gold hairline.
        Column(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(22.dp))
                .background(Peacock.heroBrush)
                .border(1.dp, Peacock.Gold.copy(alpha = 0.55f), RoundedCornerShape(22.dp))
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Text(
                when {
                    mac != null -> "CONNECTED"
                    running -> "WAITING FOR YOUR MAC"
                    else -> "NOT LINKED"
                },
                style = EyebrowStyle.copy(color = Peacock.GoldLight)
            )
            Text(mac ?: if (running) "Open McAnLink on your Mac" else "Link your Mac", style = DisplayStyle.copy(fontSize = 22.sp))
            Text(
                if (running) "Advertising on this Wi-Fi network, port $port" else "Turn the link on so your Mac can find this phone",
                style = SubtitleStyle.copy(color = Peacock.Ivory.copy(alpha = 0.85f), fontSize = 14.sp)
            )
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                if (running) OutlineButton("Turn link off") { CompanionService.stop(context) }
                else PrimaryButton("Start link") { CompanionService.start(context) }
            }
        }

        if (!notificationAccess || !batteryOk) {
            SectionLabel("Finish setup")
            SettingsGroup {
                if (!notificationAccess) {
                    NavRow(
                        title = "Allow notification access",
                        subtitle = "So your Mac can show phone notifications",
                        trailing = { Chip("Needed", Peacock.OnOrange, Peacock.Orange, Peacock.Orange) },
                        showChevron = false,
                        onClick = { context.startActivity(NotificationAccess.settingsIntent()) }
                    )
                }
                if (!notificationAccess && !batteryOk) RowDivider()
                if (!batteryOk) {
                    NavRow(
                        title = "Stay linked with the screen off",
                        subtitle = "Battery optimisation can drop the link",
                        trailing = { Chip("Fix", Peacock.OnOrange, Peacock.Orange, Peacock.Orange) },
                        showChevron = false,
                        onClick = { context.startActivity(Permissions.batteryIntent(context)) }
                    )
                }
            }
        }

        SectionLabel("Shared with your Mac")
        SettingsGroup {
            ToggleRow(
                title = "Notifications",
                subtitle = "Reply and dismiss from the Mac",
                checked = SettingsStore.isEnabled(Feature.NOTIFICATIONS),
                onCheckedChange = { SettingsStore.setEnabled(Feature.NOTIFICATIONS, it); settingsChanged(context) }
            )
            RowDivider()
            NavRow(title = "All settings", subtitle = "Linked Macs, features, connection and permissions", onClick = onOpenSettings)
            RowDivider()
            NavRow(title = "Permissions", onClick = onOpenPermissions)
        }
    }
}
