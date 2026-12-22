package com.ufu.game.ui.screens

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.ufu.game.Club

@Composable
fun NewCareerScreen(clubs: List<Club>, onStart: (String, Club) -> Unit) {
    var managerName by rememberSaveable { mutableStateOf("") }
    var selectedId by rememberSaveable { mutableStateOf(clubs.first().id) }
    val selectedClub = clubs.first { it.id == selectedId }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(24.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Text(
            text = "NEW CAREER",
            style = MaterialTheme.typography.headlineMedium,
            fontWeight = FontWeight.Bold,
        )
        Text(
            text = "Start your managerial journey.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )

        OutlinedTextField(
            value = managerName,
            onValueChange = { managerName = it },
            label = { Text("Manager name") },
            singleLine = true,
            modifier = Modifier.fillMaxWidth(),
        )

        Text("Choose your club", style = MaterialTheme.typography.titleMedium)

        clubs.forEach { club ->
            Card(
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable { selectedId = club.id },
            ) {
                Row(
                    modifier = Modifier.padding(horizontal = 12.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    RadioButton(
                        selected = club.id == selectedId,
                        onClick = { selectedId = club.id },
                    )
                    Column(Modifier.padding(start = 8.dp)) {
                        Text(
                            text = club.name,
                            style = MaterialTheme.typography.bodyLarge,
                            fontWeight = FontWeight.SemiBold,
                        )
                        Text(
                            text = "${club.league} - ${club.city}",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
            }
        }

        Button(
            onClick = { onStart(managerName, selectedClub) },
            enabled = managerName.isNotBlank(),
            modifier = Modifier.fillMaxWidth(),
        ) {
            Text("Start career")
        }
    }
}
