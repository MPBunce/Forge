package com.mpbunce.forge.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.Alignment
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** iOS system colors, so Forge looks the same on both phones. */
object Palette {
    val good = Color(0xFF34C759)
    val warn = Color(0xFFFF9500)
    val bad = Color(0xFFFF3B30)
    val pr = Color(0xFFFF9500)
}

@Composable
fun ForgeTheme(content: @Composable () -> Unit) {
    val scheme = if (isSystemInDarkTheme()) {
        darkColorScheme(
            primary = Color(0xFF0A84FF), onPrimary = Color.White, background = Color.Black, onBackground = Color.White,
            surface = Color(0xFF1C1C1E), onSurface = Color.White, surfaceTint = Color.Transparent,
            surfaceVariant = Color(0xFF2C2C2E), onSurfaceVariant = Color(0xFF8E8E93), outline = Color(0xFF48484A), outlineVariant = Color(0xFF38383A),
            secondaryContainer = Color(0xFF0A3A6B), onSecondaryContainer = Color(0xFF9CCBFF),
        )
    } else {
        lightColorScheme(
            primary = Color(0xFF007AFF), onPrimary = Color.White, background = Color(0xFFF2F2F7), onBackground = Color.Black,
            surface = Color.White, onSurface = Color.Black, surfaceTint = Color.Transparent,
            surfaceVariant = Color(0xFFE5E5EA), onSurfaceVariant = Color(0xFF6C6C70), outline = Color(0xFFC7C7CC), outlineVariant = Color(0xFFD1D1D6),
            secondaryContainer = Color(0xFFD6E8FF), onSecondaryContainer = Color(0xFF004999),
        )
    }
    val dark = isSystemInDarkTheme()
    val view = androidx.compose.ui.platform.LocalView.current
    if (!view.isInEditMode) androidx.compose.runtime.SideEffect {
        val window = (view.context as android.app.Activity).window
        androidx.core.view.WindowCompat.getInsetsController(window, view).let { it.isAppearanceLightStatusBars = !dark; it.isAppearanceLightNavigationBars = !dark }
    }
    MaterialTheme(colorScheme = scheme, content = content)
}

@Composable
fun Card(modifier: Modifier = Modifier, border: Color? = null, onClick: (() -> Unit)? = null, content: @Composable ColumnScope.() -> Unit) {
    Surface(
        modifier = modifier.fillMaxWidth(), shape = RoundedCornerShape(12.dp), color = MaterialTheme.colorScheme.surface,
        tonalElevation = 0.dp, shadowElevation = 0.dp,
        border = border?.let { androidx.compose.foundation.BorderStroke(1.5.dp, it) },
    ) {
        Column(
            Modifier.then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp), content = content,
        )
    }
}

/** One rounded container holding rows with hairline dividers, like an inset grouped list. */
@Composable
fun GroupedList(content: @Composable ColumnScope.() -> Unit) =
    Surface(Modifier.fillMaxWidth(), shape = RoundedCornerShape(12.dp), color = MaterialTheme.colorScheme.surface) { Column(content = content) }

@Composable
fun GroupDivider() = androidx.compose.material3.Divider(Modifier.padding(start = 16.dp), color = MaterialTheme.colorScheme.outlineVariant)

/** A tappable row for a [GroupedList], with a chevron on the right. */
@Composable
fun ListRow(onClick: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClick = onClick).padding(horizontal = 16.dp, vertical = 14.dp), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp), content = content)
        Text("›", fontSize = 24.sp, color = MaterialTheme.colorScheme.outline, modifier = Modifier.padding(start = 8.dp))
    }
}

/** What an empty list shows, centred: an icon, a title, a line of help and one button. */
@Composable
fun EmptyState(icon: androidx.compose.ui.graphics.vector.ImageVector, title: String, text: String, button: String, onClick: () -> Unit) {
    Column(Modifier.fillMaxWidth().padding(top = 96.dp, start = 32.dp, end = 32.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        androidx.compose.material3.Icon(icon, null, Modifier.height(48.dp), tint = MaterialTheme.colorScheme.onSurfaceVariant)
        Text(title, fontSize = 22.sp, fontWeight = FontWeight.Bold)
        Text(text, color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        androidx.compose.material3.TextButton(onClick = onClick) { Text(button, fontSize = 17.sp) }
    }
}

/** An iOS-style segmented control: a grey track with the chosen option as a raised white pill, spanning the full width. */
@Composable
fun Segmented(options: List<String>, selected: String, onSelect: (String) -> Unit, modifier: Modifier = Modifier) {
    Row(modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).background(MaterialTheme.colorScheme.surfaceVariant).padding(2.dp)) {
        options.forEach { o ->
            val on = o == selected
            Box(
                Modifier.weight(1f).clip(RoundedCornerShape(8.dp))
                    .background(if (on) MaterialTheme.colorScheme.surface else Color.Transparent)
                    .clickable { onSelect(o) }.padding(vertical = 7.dp),
                contentAlignment = Alignment.Center,
            ) { Text(o, fontSize = 14.sp, fontWeight = if (on) FontWeight.SemiBold else FontWeight.Normal, color = if (on) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant) }
        }
    }
}

/** The big page title each tab opens with, like a navigation bar's large title. */
@Composable
fun LargeTitle(text: String) =
    Text(text, Modifier.padding(start = 16.dp, end = 16.dp, top = 8.dp), fontSize = 34.sp, fontWeight = FontWeight.Bold)

@Composable
fun SectionLabel(text: String, modifier: Modifier = Modifier) =
    Text(text, modifier = modifier, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.onSurfaceVariant)

@Composable
fun Caption(text: String, modifier: Modifier = Modifier, color: Color = MaterialTheme.colorScheme.onSurfaceVariant) =
    Text(text, modifier = modifier, style = MaterialTheme.typography.bodySmall, color = color)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TopBar(title: String, onBack: (() -> Unit)?, actions: @Composable RowScope.() -> Unit = {}) {
    TopAppBar(
        colors = androidx.compose.material3.TopAppBarDefaults.topAppBarColors(containerColor = MaterialTheme.colorScheme.background),
        title = { Text(title, fontWeight = FontWeight.SemiBold, maxLines = 1) },
        navigationIcon = { if (onBack != null) IconButton(onClick = onBack) { Icon(Icons.Filled.ArrowBack, "Back") } },
        actions = actions,
    )
}

@Composable
fun Bar(fraction: Double, color: Color, modifier: Modifier = Modifier) {
    Box(modifier.fillMaxWidth().height(6.dp).clip(CircleShape).background(MaterialTheme.colorScheme.surfaceVariant)) {
        Box(Modifier.fillMaxWidth(fraction.coerceIn(0.0, 1.0).toFloat()).height(6.dp).clip(CircleShape).background(color))
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun <T> Chips(options: List<T>, selected: T?, label: (T) -> String, onSelect: (T) -> Unit, modifier: Modifier = Modifier) {
    LazyRow(modifier = modifier, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        items(options.size) { i ->
            val o = options[i]
            FilterChip(selected = o == selected, onClick = { onSelect(o) }, label = { Text(label(o)) })
        }
    }
}

fun digits(s: String, decimal: Boolean): String {
    val out = StringBuilder(); var point = false
    for (c in s) {
        if (c in '0'..'9') out.append(c)
        else if (decimal && (c == '.' || c == ',') && !point) { out.append('.'); point = true }
    }
    return out.toString()
}

@Composable
fun NumberField(value: String, onChange: (String) -> Unit, label: String, modifier: Modifier = Modifier, decimal: Boolean = true) {
    OutlinedTextField(
        value = value, onValueChange = { onChange(digits(it, decimal)) }, label = { Text(label) }, singleLine = true,
        keyboardOptions = KeyboardOptions(keyboardType = if (decimal) KeyboardType.Decimal else KeyboardType.Number), modifier = modifier,
    )
}

@Composable
fun KeyRow(label: String, value: String) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(label, color = MaterialTheme.colorScheme.onSurfaceVariant); Text(value, fontWeight = FontWeight.Medium)
    }
}

@Composable
fun Pill(text: String, color: Color) = Text(
    text, color = Color.White, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.labelMedium,
    modifier = Modifier.clip(RoundedCornerShape(50)).background(color).padding(horizontal = 12.dp, vertical = 4.dp),
)

fun num(w: Double?): String = w?.let { com.mpbunce.forge.core.WeightConverter.format(it) } ?: ""
