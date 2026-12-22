package com.ufu.game

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel

data class Club(
    val id: String,
    val name: String,
    val city: String,
    val league: String,
)

data class Career(
    val managerName: String,
    val club: Club,
    val season: String,
    val date: String,
)

/**
 * Small fictional starting world. Will be replaced by the generated world
 * database (SQLite) in the world-database milestone.
 */
class FictionalWorld {
    val clubs: List<Club> = listOf(
        Club("marmara", "Marmara SK", "Istanbul", "Super Lig"),
        Club("anadolu", "Anadolu Yildiz", "Ankara", "Super Lig"),
        Club("ege", "Ege United", "Izmir", "Super Lig"),
        Club("karadeniz", "Karadeniz FC", "Trabzon", "Super Lig"),
    )
}

class GameViewModel : ViewModel() {
    val world = FictionalWorld()

    var career: Career? by mutableStateOf(null)
        private set

    fun startCareer(managerName: String, club: Club) {
        career = Career(
            managerName = managerName.trim(),
            club = club,
            season = "2026/27",
            date = "1 Jul 2026",
        )
    }
}
