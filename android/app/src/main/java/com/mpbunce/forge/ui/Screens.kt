package com.mpbunce.forge.ui

import androidx.compose.foundation.clickable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.FitnessCenter
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.forge.AppViewModel
import com.mpbunce.forge.Screen
import com.mpbunce.forge.core.Cycle
import com.mpbunce.forge.core.PersonalBests
import com.mpbunce.forge.core.SetStatus
import com.mpbunce.forge.core.Settings
import com.mpbunce.forge.core.Template
import com.mpbunce.forge.core.TrainingDay
import com.mpbunce.forge.core.WeightConverter
import com.mpbunce.forge.core.WeightRounding
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

internal fun date(ms: Long): String = DateTimeFormatter.ofPattern("MMM d", Locale.getDefault()).format(Instant.ofEpochMilli(ms).atZone(ZoneId.systemDefault()))
internal val bottomSpace = Modifier.padding(start = 16.dp, end = 16.dp, top = 16.dp, bottom = 24.dp)

@Composable
fun TodayScreen(vm: AppViewModel) {
    val cycles by vm.cycles.collectAsState()
    val active = cycles.firstOrNull { !it.isCompleted }
    val next = active?.nextDay
    val weekAgo = System.currentTimeMillis() - 7 * 86_400_000L
    val doneThisWeek = cycles.flatMap { it.days }.count { (it.completedDate ?: 0) >= weekAgo }

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).then(bottomSpace), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Caption(java.time.LocalDate.now().format(java.time.format.DateTimeFormatter.ofPattern("EEEE, MMMM d")))
        if (active == null || next == null) {
            Card {
                Text("Ready to lift?", fontSize = 24.sp, fontWeight = FontWeight.Bold)
                Text(if (cycles.isEmpty()) "Pick a program and Forge lines up every workout." else "Your last cycle is finished. Start a new one.", color = MaterialTheme.colorScheme.onSurfaceVariant)
                Button(onClick = { vm.open(Screen.NewCycle) }, modifier = Modifier.fillMaxWidth()) { Text("Choose a program") }
            }
        } else {
            Card(border = MaterialTheme.colorScheme.primary) {
                Caption("Up next · ${active.template}")
                Text(next.displayName, fontSize = 24.sp, fontWeight = FontWeight.Bold)
                Caption("${next.exercises.size} exercises · ${next.totalSets} sets")
                next.ordered.take(5).forEach { Text("• ${it.name}  ${it.sets.size}×") }
                Button(onClick = { vm.open(Screen.Workout(next.id)) }, modifier = Modifier.fillMaxWidth()) {
                    Text(if (next.completedSets > 0) "Continue workout" else "Start workout")
                }
            }
            Card {
                SectionLabel("Cycle progress")
                Bar(active.completedDayCount.toDouble() / active.days.size, MaterialTheme.colorScheme.primary)
                KeyRow("Days done", "${active.completedDayCount} of ${active.days.size}")
                KeyRow("Workouts this week", doneThisWeek.toString())
            }
        }
        RunningCard(vm)
        StepsCard(vm)
        DailyWorkCard(vm)
        val recent = cycles.flatMap { it.days }.filter { it.completedDate != null }.sortedByDescending { it.completedDate }.take(5)
        if (recent.isNotEmpty()) Card {
            SectionLabel("Recent workouts")
            recent.forEach { d ->
                Row(Modifier.fillMaxWidth().clickable { vm.open(Screen.Workout(d.id)) }, horizontalArrangement = Arrangement.SpaceBetween) {
                    Text(d.displayName, modifier = Modifier.weight(1f), maxLines = 1)
                    Caption("${date(d.completedDate!!)} · ${d.exercises.flatMap { it.sets }.count { it.status == SetStatus.Done }} sets")
                }
            }
        }
    }
}

@Composable
fun CyclesScreen(vm: AppViewModel) {
    val cycles by vm.cycles.collectAsState()
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).then(bottomSpace), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Segmented(listOf("Strength", "Running"), vm.trainingKind, { vm.trainingKind = it })
        if (vm.trainingKind == "Running") PlansSection(vm)
        else if (cycles.isEmpty()) EmptyState(Icons.Filled.FitnessCenter, "No Cycles", "Start an exercise routine by adding a cycle!", "Add A Cycle") { vm.open(Screen.NewCycle) }
        else GroupedList {
            cycles.forEachIndexed { i, c ->
                if (i > 0) GroupDivider()
                ListRow({ vm.open(Screen.CycleDetail(c.id)) }) {
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text(c.template, fontWeight = FontWeight.SemiBold, fontSize = 17.sp)
                        if (c.isCompleted) Pill("Finished", Palette.good)
                    }
                    Caption("Started ${date(c.startDate)} · ${c.weightUnit}")
                    Bar(if (c.days.isEmpty()) 0.0 else c.completedDayCount.toDouble() / c.days.size, if (c.isCompleted) Palette.good else MaterialTheme.colorScheme.primary)
                    Caption("${c.completedDayCount} of ${c.days.size} days done")
                }
            }
        }
    }
}

@Composable
fun CycleDetailScreen(vm: AppViewModel, id: Long) {
    val cycles by vm.cycles.collectAsState()
    val c = cycles.firstOrNull { it.id == id }
    var confirm by remember { mutableStateOf(false) }
    Scaffold(topBar = { TopBar(c?.template ?: "Cycle", vm::back) { TextButton(onClick = { confirm = true }) { Text("Delete") } } }) { pad ->
        if (c != null) Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).then(bottomSpace), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            c.sortedDays.forEach { d -> DayCard(d, d == c.nextDay) { vm.open(Screen.Workout(d.id)) } }
        }
        if (confirm && c != null) AlertDialog(
            onDismissRequest = { confirm = false }, title = { Text("Delete ${c.template}?") },
            text = { Text("All of its workouts and logged sets are deleted. This can't be undone.") },
            confirmButton = { TextButton(onClick = { confirm = false; vm.deleteCycle(c); vm.back() }) { Text("Delete", color = MaterialTheme.colorScheme.error) } },
            dismissButton = { TextButton(onClick = { confirm = false }) { Text("Cancel") } },
        )
    }
}

@Composable
private fun DayCard(d: TrainingDay, isNext: Boolean, onClick: () -> Unit) {
    Card(border = if (isNext) MaterialTheme.colorScheme.primary else null, onClick = onClick) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
            Text(d.displayName, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
            if (d.completedDate != null) Pill("✓ ${date(d.completedDate!!)}", Palette.good) else if (isNext) Pill("Next", MaterialTheme.colorScheme.primary)
        }
        Caption(d.ordered.joinToString(", ") { it.name }, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
fun NewCycleScreen(vm: AppViewModel) {
    val settings by vm.settings.collectAsState()
    var pick by remember { mutableStateOf<Template?>(null) }
    Scaffold(topBar = { TopBar("Choose a program", vm::back) }) { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).then(bottomSpace), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Template.all.forEach { t ->
                Card(onClick = { pick = t }) {
                    Text(t.name, fontWeight = FontWeight.Bold, fontSize = 18.sp)
                    Text(t.description)
                    Caption(t.duration + if (t.type.usesTrainingMaxes) " · uses your training maxes" else "")
                }
            }
        }
        pick?.let { t ->
            val m = settings.trainingMaxes
            AlertDialog(
                onDismissRequest = { pick = null }, title = { Text("Start ${t.name}?") },
                text = {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("Weights are in ${settings.unit}.")
                        if (t.type.usesTrainingMaxes) Text("Training maxes: squat ${WeightConverter.format(m.squat)}, bench ${WeightConverter.format(m.bench)}, deadlift ${WeightConverter.format(m.deadlift)}, press ${WeightConverter.format(m.press)}. Change them in Settings.")
                    }
                },
                confirmButton = { TextButton(onClick = { pick = null; vm.startCycle(t) }) { Text("Start") } },
                dismissButton = { TextButton(onClick = { pick = null }) { Text("Cancel") } },
            )
        }
    }
}

@Composable
fun ProgressScreen(vm: AppViewModel) {
    val cycles by vm.cycles.collectAsState()
    val lifts = remember(cycles) { PersonalBests.lifts(cycles).mapNotNull { n -> PersonalBests.best(n, cycles)?.let { n to it } } }
        .sortedByDescending { it.second.estimatedMax }
    var section by androidx.compose.runtime.saveable.rememberSaveable { mutableStateOf("Charts") }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).then(bottomSpace), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Segmented(listOf("Charts", "Goals", "PRs"), section, { section = it })
        if (section == "Charts") ChartsSection(vm)
        if (section == "Goals") GoalsSection(vm)
        if (section == "PRs") {
        SectionLabel("Personal bests")
        if (lifts.isEmpty()) Caption("Log some sets and your best lifts show up here.")
        lifts.forEach { (name, b) ->
            Card(onClick = { vm.open(Screen.Lift(name)) }) {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text(name, fontWeight = FontWeight.SemiBold)
                    Text("${WeightConverter.format(b.weight)} ${if (b.usesKilograms) "kg" else "lbs"} × ${b.reps}", fontWeight = FontWeight.Bold)
                }
                Caption("Estimated max ${WeightConverter.format(Math.rint(if (b.usesKilograms) WeightConverter.lbsToKg(b.estimatedMax) else b.estimatedMax))} ${if (b.usesKilograms) "kg" else "lbs"}")
            }
        }
        }
    }
}

@Composable
fun LiftScreen(vm: AppViewModel, name: String) {
    val cycles by vm.cycles.collectAsState()
    val key = PersonalBests.key(name)
    val sessions = cycles.flatMap { c -> c.days.map { d -> c to d } }
        .filter { (_, d) -> d.completedDate != null }
        .sortedByDescending { it.second.completedDate }
        .mapNotNull { (c, d) ->
            val ex = d.exercises.firstOrNull { PersonalBests.key(it.name) == key } ?: return@mapNotNull null
            val done = ex.orderedSets.filter { it.status == SetStatus.Done }
            if (done.isEmpty()) null else Triple(c, d, done)
        }
    Scaffold(topBar = { TopBar(name, vm::back) }) { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).then(bottomSpace), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            if (sessions.isEmpty()) Caption("No finished sessions yet.")
            sessions.forEach { (c, d, sets) ->
                Card {
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text(d.displayName, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f), maxLines = 1)
                        Caption(date(d.completedDate!!))
                    }
                    Text(sets.joinToString("  ") { "${num(it.weight).ifEmpty { "BW" }}×${it.reps ?: "-"}" } + "  ${c.weightUnit}")
                }
            }
        }
    }
}

@Composable
fun SettingsScreen(vm: AppViewModel, asTab: Boolean = false) {
    val s by vm.settings.collectAsState()
    fun text(v: Double) = WeightConverter.format(v)
    val content: @Composable (androidx.compose.foundation.layout.PaddingValues) -> Unit = { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).then(bottomSpace), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Card {
                SectionLabel("Units")
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                    Text("Use kilograms"); Switch(checked = s.usesKilograms, onCheckedChange = { vm.updateSettings(s.copy(usesKilograms = it)) })
                }
                Caption("Cycles keep the unit they were started in.")
            }
            Card {
                SectionLabel("Equipment")
                Caption("Bar weight")
                Chips(if (s.usesKilograms) WeightRounding.barbellOptionsKg else WeightRounding.barbellOptionsLbs, s.bar, { text(it) + " " + s.unit }, onSelect = {
                    vm.updateSettings(if (s.usesKilograms) s.copy(barbellKg = it) else s.copy(barbellLbs = it))
                })
                Caption("Smallest plate")
                Chips(if (s.usesKilograms) WeightRounding.plateOptionsKg else WeightRounding.plateOptionsLbs, s.smallestPlate, { text(it) + " " + s.unit }, onSelect = {
                    vm.updateSettings(if (s.usesKilograms) s.copy(smallestPlateKg = it) else s.copy(smallestPlateLbs = it))
                })
            }
            Card {
                SectionLabel("Daily step goal")
                Chips(listOf(5_000, 7_500, 10_000, 12_500, 15_000), vm.stepGoal, { "%,d".format(it) }, onSelect = { vm.saveStepGoal(it) })
            }
            Card {
                SectionLabel("Rest timer")
                Chips(listOf(0, 60, 90, 120, 150, 180, 240, 300), s.restSeconds, { if (it == 0) "Off" else "${it / 60}:${"%02d".format(it % 60)}" }, onSelect = { vm.updateSettings(s.copy(restSeconds = it)) })
            }
            Card {
                SectionLabel("Training maxes (${s.unit})")
                Caption("Used by 5/3/1. Percentages are taken from these when a cycle starts.")
                MaxField("Squat", s.display(s.squatMax), s.unit) { vm.updateSettings(s.copy(squatMax = s.toStorage(it))) }
                MaxField("Bench press", s.display(s.benchMax), s.unit) { vm.updateSettings(s.copy(benchMax = s.toStorage(it))) }
                MaxField("Deadlift", s.display(s.deadliftMax), s.unit) { vm.updateSettings(s.copy(deadliftMax = s.toStorage(it))) }
                MaxField("Overhead press", s.display(s.pressMax), s.unit) { vm.updateSettings(s.copy(pressMax = s.toStorage(it))) }
            }
        }
    }
    if (asTab) content(androidx.compose.foundation.layout.PaddingValues(0.dp))
    else Scaffold(topBar = { TopBar("Settings", vm::back) }) { pad -> content(pad) }
}

@Composable
private fun MaxField(label: String, value: Double, unit: String, onSave: (Double) -> Unit) {
    var t by remember(value, unit) { mutableStateOf(WeightConverter.format(value)) }
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        NumberField(t, { t = it }, label, Modifier.weight(1f))
        OutlinedButton(onClick = { t.toDoubleOrNull()?.let(onSave) }, enabled = t.toDoubleOrNull() != null && t.toDoubleOrNull() != value) { Text("Save") }
    }
}
