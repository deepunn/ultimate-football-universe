package com.ufu.game.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

// UFU identity: pitch green, deep charcoal, trophy gold.
val PitchGreen = Color(0xFF2E7D32)
val DeepGreen = Color(0xFF1B5E3B)
val TrophyGold = Color(0xFFD4AF37)
val Charcoal = Color(0xFF0E1116)
val SurfaceDark = Color(0xFF161A21)
val SurfaceVariantDark = Color(0xFF1F242D)
val OnDark = Color(0xFFE8EAED)
val MutedOnDark = Color(0xFFB8BEC9)
val OutlineDark = Color(0xFF3A4150)

private val UfuDarkColors = darkColorScheme(
    primary = TrophyGold,
    onPrimary = Charcoal,
    secondary = PitchGreen,
    onSecondary = Color.White,
    tertiary = DeepGreen,
    background = Charcoal,
    onBackground = OnDark,
    surface = SurfaceDark,
    onSurface = OnDark,
    surfaceVariant = SurfaceVariantDark,
    onSurfaceVariant = MutedOnDark,
    outline = OutlineDark,
)

/**
 * Dark-first theme for the management experience. A light theme will be added
 * as part of the user-customisable appearance settings milestone.
 */
@Composable
fun UfuTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = UfuDarkColors, content = content)
}
