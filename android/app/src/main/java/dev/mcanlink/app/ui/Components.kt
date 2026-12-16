package dev.mcanlink.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

val DisplayStyle = TextStyle(fontFamily = FontFamily.Serif, fontWeight = FontWeight.SemiBold, color = Peacock.Ivory)
val EyebrowStyle = TextStyle(fontSize = 11.sp, letterSpacing = 1.4.sp, fontWeight = FontWeight.SemiBold, color = Peacock.GoldLight)
val TitleStyle = TextStyle(fontSize = 16.sp, lineHeight = 22.sp, color = Peacock.Ivory)
val SubtitleStyle = TextStyle(fontSize = 13.sp, lineHeight = 18.sp, color = Peacock.Muted)

@Composable
fun ScreenHeader(title: String, onBack: (() -> Unit)?) {
    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(bottom = 4.dp)) {
        if (onBack != null) {
            IconButton(onClick = onBack) {
                Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back", tint = Peacock.Ivory)
            }
        }
        Text(title, style = DisplayStyle.copy(fontSize = if (onBack == null) 30.sp else 26.sp))
    }
}

@Composable
fun SectionLabel(text: String, modifier: Modifier = Modifier) {
    Text(text.uppercase(), style = EyebrowStyle, modifier = modifier.padding(start = 6.dp, top = 8.dp, bottom = 8.dp))
}

/** Dark rounded group with a gold hairline; rows are separated by thin dividers. */
@Composable
fun SettingsGroup(content: @Composable ColumnScope.() -> Unit) {
    Column(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(Peacock.Surface)
            .border(1.dp, Peacock.Gold.copy(alpha = 0.32f), RoundedCornerShape(20.dp)),
        content = content
    )
}

@Composable
fun RowDivider() = HorizontalDivider(color = Peacock.Ivory.copy(alpha = 0.08f), thickness = 1.dp)

@Composable
fun IconTile(icon: ImageVector, brush: Brush, tint: Color = Peacock.Ivory) {
    Box(
        Modifier.size(36.dp).clip(RoundedCornerShape(10.dp)).background(brush),
        contentAlignment = Alignment.Center
    ) { Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(18.dp)) }
}

@Composable
fun SoonChip() = Chip("Soon", Peacock.GoldLight, Peacock.Gold.copy(alpha = 0.12f), Peacock.Gold.copy(alpha = 0.45f))

@Composable
fun Chip(text: String, fg: Color, bg: Color, border: Color) {
    Text(
        text,
        color = fg,
        fontSize = 11.sp,
        fontWeight = FontWeight.SemiBold,
        maxLines = 1,
        softWrap = false,
        modifier = Modifier
            .clip(RoundedCornerShape(10.dp))
            .background(bg)
            .border(1.dp, border, RoundedCornerShape(10.dp))
            .padding(horizontal = 8.dp, vertical = 2.dp)
    )
}

@Composable
fun AllowedPill() = Chip("Allowed", Color(0xFF9FE6DC), Color(0x245FD3C4), Color(0x805FD3C4))

@Composable
fun peacockSwitchColors() = SwitchDefaults.colors(
    checkedThumbColor = Peacock.Ivory,
    checkedTrackColor = Peacock.Orange,
    checkedBorderColor = Peacock.Orange,
    uncheckedThumbColor = Peacock.Muted,
    uncheckedTrackColor = Peacock.SurfaceHigh,
    uncheckedBorderColor = Peacock.Gold.copy(alpha = 0.4f),
    disabledUncheckedTrackColor = Peacock.SurfaceHigh.copy(alpha = 0.5f),
    disabledUncheckedThumbColor = Peacock.Muted.copy(alpha = 0.5f),
    disabledUncheckedBorderColor = Peacock.Gold.copy(alpha = 0.2f),
)

/** A row with optional leading tile, title, subtitle and a trailing switch. */
@Composable
fun ToggleRow(
    title: String,
    subtitle: String?,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit,
    enabled: Boolean = true,
    leading: (@Composable () -> Unit)? = null,
    badge: (@Composable () -> Unit)? = null,
    subtitleColor: Color = Peacock.Muted,
) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = 64.dp)
            .clickable(enabled = enabled) { onCheckedChange(!checked) }
            .padding(horizontal = 14.dp, vertical = 10.dp)
    ) {
        leading?.invoke()
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                // The title shrinks and wraps; the badge keeps its natural width.
                Text(
                    title,
                    style = TitleStyle.copy(color = if (enabled) Peacock.Ivory else Peacock.Ivory.copy(alpha = 0.7f)),
                    modifier = Modifier.weight(1f, fill = false)
                )
                badge?.invoke()
            }
            if (subtitle != null) Text(subtitle, style = SubtitleStyle.copy(color = subtitleColor))
        }
        Switch(checked = checked, onCheckedChange = onCheckedChange, enabled = enabled, colors = peacockSwitchColors())
    }
}

/** A row that navigates or acts, with an optional trailing element and chevron. */
@Composable
fun NavRow(
    title: String,
    subtitle: String? = null,
    leading: (@Composable () -> Unit)? = null,
    trailing: (@Composable () -> Unit)? = null,
    subtitleColor: Color = Peacock.Muted,
    titleColor: Color = Peacock.Ivory,
    showChevron: Boolean = true,
    onClick: () -> Unit,
) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = 60.dp)
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 10.dp)
    ) {
        leading?.invoke()
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = TitleStyle.copy(color = titleColor))
            if (subtitle != null) Text(subtitle, style = SubtitleStyle.copy(color = subtitleColor))
        }
        trailing?.invoke()
        if (showChevron) {
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null, tint = Peacock.GoldLight)
        }
    }
}

@Composable
fun InfoRow(label: String, value: String, valueStyle: TextStyle = TitleStyle) {
    Row(
        Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 12.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(label, style = SubtitleStyle.copy(fontSize = 15.sp))
        Spacer(Modifier.width(12.dp))
        Text(value, style = valueStyle)
    }
}

/** Orange gradient pill with dark text, the app's one primary-action style. */
@Composable
fun PrimaryButton(label: String, modifier: Modifier = Modifier, compact: Boolean = false, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        colors = ButtonDefaults.buttonColors(containerColor = Color.Transparent),
        contentPadding = PaddingValues(0.dp),
        shape = RoundedCornerShape(24.dp),
        modifier = modifier.height(if (compact) 34.dp else 46.dp)
    ) {
        Box(
            Modifier
                .background(Peacock.actionBrush, RoundedCornerShape(24.dp))
                .padding(horizontal = if (compact) 14.dp else 22.dp, vertical = if (compact) 6.dp else 12.dp),
            contentAlignment = Alignment.Center
        ) {
            Text(label, color = Peacock.OnOrange, fontWeight = FontWeight.Bold, fontSize = if (compact) 13.sp else 15.sp)
        }
    }
}

/** Outlined pill in orange (destructive) or gold (neutral). */
@Composable
fun OutlineButton(label: String, modifier: Modifier = Modifier, destructive: Boolean = false, onClick: () -> Unit) {
    val color = if (destructive) Peacock.Orange else Peacock.Gold
    Box(
        modifier
            .heightIn(min = 50.dp)
            .clip(RoundedCornerShape(25.dp))
            .background(color.copy(alpha = 0.1f))
            .border(1.dp, color.copy(alpha = 0.6f), RoundedCornerShape(25.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 18.dp, vertical = 14.dp),
        contentAlignment = Alignment.Center
    ) {
        Text(label, color = if (destructive) Color(0xFFF3A25B) else Peacock.Ivory, fontWeight = FontWeight.SemiBold)
    }
}

/** Formats a device id as the "security code" shown on both devices. */
fun securityCode(deviceId: String): String = deviceId.take(16).chunked(4).joinToString(" · ")
