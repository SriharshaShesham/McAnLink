package dev.mcanlink.app.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import dev.mcanlink.app.BuildConfig
import dev.mcanlink.app.update.UpdateChecker

/** Checks GitHub once per launch and asks to update when a newer release exists. */
@Composable
fun UpdatePrompt() {
    val context = LocalContext.current
    val info by UpdateChecker.available.collectAsState()
    val downloading by UpdateChecker.downloading.collectAsState()
    var dismissedVersion by rememberSaveable { mutableStateOf<String?>(null) }

    LaunchedEffect(Unit) { if (UpdateChecker.enabled) UpdateChecker.check(context) }

    val update = info ?: return
    if (dismissedVersion == update.version || downloading) return
    AlertDialog(
        onDismissRequest = { dismissedVersion = update.version },
        containerColor = Peacock.Surface,
        title = { Text("Update available", style = DisplayStyle.copy(fontSize = 22.sp)) },
        text = {
            Column(Modifier.heightIn(max = 320.dp).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("McAnLink ${update.version} is ready. You have ${BuildConfig.VERSION_NAME}.", style = TitleStyle)
                if (update.notes.isNotBlank()) Text(update.notes, style = SubtitleStyle)
                if (!UpdateChecker.canInstall(context)) {
                    Text("Android will ask you to allow installs from McAnLink first.", style = SubtitleStyle.copy(color = Peacock.GoldLight))
                }
            }
        },
        confirmButton = {
            PrimaryButton("Update now", compact = true) {
                if (!UpdateChecker.canInstall(context)) context.startActivity(UpdateChecker.installPermissionIntent(context))
                else { UpdateChecker.download(context, update); dismissedVersion = update.version }
            }
        },
        dismissButton = { TextButton(onClick = { dismissedVersion = update.version }) { Text("Later", color = Peacock.GoldLight) } }
    )
}
