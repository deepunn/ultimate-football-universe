package com.ufu.game.ui

import androidx.compose.runtime.Composable
import androidx.lifecycle.viewmodel.compose.viewModel
import com.ufu.game.GameViewModel
import com.ufu.game.ui.nav.AppShell
import com.ufu.game.ui.screens.NewCareerScreen

@Composable
fun AppRoot(vm: GameViewModel = viewModel()) {
    val career = vm.career
    if (career == null) {
        NewCareerScreen(clubs = vm.world.clubs, onStart = vm::startCareer)
    } else {
        AppShell(career = career)
    }
}
