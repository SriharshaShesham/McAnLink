package dev.mcanlink.app.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color

/**
 * McAnLink's peacock palette, shared with the Mac app and the design canvas.
 * Orange is the primary action, teal/blue the surfaces and selection, gold the
 * ornament. Text on orange is dark for contrast.
 */
object Peacock {
    val Midnight = Color(0xFF071A2B)
    val Surface = Color(0xFF0C253A)
    val SurfaceHigh = Color(0xFF12304A)
    val Blue = Color(0xFF0B3D63)
    val Teal = Color(0xFF0E7C86)
    val Feather = Color(0xFF138A6B)
    val Gold = Color(0xFFD9A441)
    val GoldLight = Color(0xFFE9C77E)
    val Orange = Color(0xFFF07F2E)
    val OrangeLight = Color(0xFFF59A45)
    val OrangeDeep = Color(0xFFE0661F)
    val Ivory = Color(0xFFF5EFE3)
    val Muted = Color(0xFFA9B8C6)
    val OnOrange = Color(0xFF1A0E05)

    val heroBrush = Brush.linearGradient(listOf(Teal, Blue))
    val actionBrush = Brush.linearGradient(listOf(OrangeLight, OrangeDeep))
    val groundBrush = Brush.verticalGradient(listOf(Color(0xFF0C2A44), Midnight))
}

private val PeacockScheme = darkColorScheme(
    primary = Peacock.Orange,
    onPrimary = Peacock.OnOrange,
    primaryContainer = Peacock.OrangeDeep,
    onPrimaryContainer = Peacock.OnOrange,
    secondary = Peacock.Teal,
    onSecondary = Peacock.Ivory,
    secondaryContainer = Peacock.Blue,
    onSecondaryContainer = Peacock.Ivory,
    tertiary = Peacock.Gold,
    onTertiary = Peacock.OnOrange,
    background = Peacock.Midnight,
    onBackground = Peacock.Ivory,
    surface = Peacock.Surface,
    onSurface = Peacock.Ivory,
    surfaceVariant = Peacock.SurfaceHigh,
    onSurfaceVariant = Peacock.Muted,
    outline = Peacock.Gold.copy(alpha = 0.45f),
    outlineVariant = Peacock.Gold.copy(alpha = 0.25f),
)

@Composable
fun McAnLinkTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = PeacockScheme, content = content)
}
