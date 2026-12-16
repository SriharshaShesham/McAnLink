package dev.mcanlink.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import dev.mcanlink.app.pairing.PairingManager
import dev.mcanlink.app.pairing.PairingRequest

/** "Is this your Mac?": the same 6 digits must show on both screens. */
@Composable
fun PairingScreen(request: PairingRequest) {
    val context = LocalContext.current
    Column(
        Modifier.fillMaxSize().padding(horizontal = 24.dp, vertical = 24.dp),
        verticalArrangement = Arrangement.spacedBy(22.dp)
    ) {
        Text("LINK A NEW MAC", style = EyebrowStyle)
        Text("Is this your Mac?", style = DisplayStyle.copy(fontSize = 34.sp))
        Text(
            "The same numbers should be showing on ${request.macName} right now.",
            style = SubtitleStyle.copy(fontSize = 15.sp, color = Color(0xFFC9D4DE))
        )
        Column(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(22.dp))
                .background(Brush.linearGradient(listOf(Color(0xFF0D2C46), Color(0xFF0A2236))))
                .border(1.dp, Peacock.Gold.copy(alpha = 0.5f), RoundedCornerShape(22.dp))
                .padding(vertical = 36.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Text(
                request.code.chunked(2).joinToString(" "),
                color = Color(0xFFF2D594), fontFamily = FontFamily.Monospace,
                fontSize = 46.sp, fontWeight = FontWeight.Medium, letterSpacing = 4.sp
            )
            Text("Derived from both devices' keys", style = SubtitleStyle)
        }
        Text(
            "McAnLink remembers this Mac's key. Only this Mac can connect, and nothing goes through a server.",
            style = SubtitleStyle.copy(color = Color(0xFFD6EEF0))
        )
        Spacer(Modifier.weight(1f))
        PrimaryButton("Yes, they match", Modifier.fillMaxWidth()) { PairingManager.respond(context, true) }
        OutlineButton("Numbers are different", Modifier.fillMaxWidth()) { PairingManager.respond(context, false) }
    }
}
