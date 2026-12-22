package com.ufu.game.ui.nav

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.Icon
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationRail
import androidx.compose.material3.NavigationRailItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.unit.dp
import com.ufu.game.Career
import com.ufu.game.ui.screens.DashboardScreen
import com.ufu.game.ui.screens.MoreScreen
import com.ufu.game.ui.screens.SquadScreen

enum class Destination(val label: String, val icon: ImageVector) {
    Club("Club", Icons.Filled.Home),
    Squad("Squad", Icons.Filled.Person),
    More("More", Icons.Filled.Settings),
}

/**
 * Adaptive shell: side rail on tablets, bottom bar on phones.
 */
@Composable
fun AppShell(career: Career) {
    var current by rememberSaveable { mutableStateOf(Destination.Club) }

    BoxWithConstraints(Modifier.fillMaxSize()) {
        val wideLayout = maxWidth >= 720.dp
        if (wideLayout) {
            Row(Modifier.fillMaxSize()) {
                NavigationRail {
                    Destination.entries.forEach { destination ->
                        NavigationRailItem(
                            selected = current == destination,
                            onClick = { current = destination },
                            icon = { Icon(destination.icon, contentDescription = destination.label) },
                            label = { Text(destination.label) },
                        )
                    }
                }
                Box(Modifier.weight(1f)) {
                    ScreenContent(destination = current, career = career)
                }
            }
        } else {
            Scaffold(
                bottomBar = {
                    NavigationBar {
                        Destination.entries.forEach { destination ->
                            NavigationBarItem(
                                selected = current == destination,
                                onClick = { current = destination },
                                icon = { Icon(destination.icon, contentDescription = destination.label) },
                                label = { Text(destination.label) },
                            )
                        }
                    }
                }
            ) { padding ->
                Box(Modifier.padding(padding)) {
                    ScreenContent(destination = current, career = career)
                }
            }
        }
    }
}

@Composable
private fun ScreenContent(destination: Destination, career: Career) {
    when (destination) {
        Destination.Club -> DashboardScreen(career)
        Destination.Squad -> SquadScreen()
        Destination.More -> MoreScreen()
    }
}
