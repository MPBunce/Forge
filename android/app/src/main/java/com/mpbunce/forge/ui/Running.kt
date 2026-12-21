package com.mpbunce.forge.ui

import android.app.DatePickerDialog
import androidx.compose.foundation.clickable
import androidx.compose.material.icons.filled.DirectionsRun
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.forge.AppViewModel
import com.mpbunce.forge.Screen
import com.mpbunce.forge.core.LoggedRun
import com.mpbunce.forge.core.RaceDistance
import com.mpbunce.forge.core.RaceGoals
import com.mpbunce.forge.core.RaceResult
import com.mpbunce.forge.core.RaceTime
import com.mpbunce.forge.core.RunPlan
import com.mpbunce.forge.core.RunPlanTemplate
import com.mpbunce.forge.core.RunSession
import com.mpbunce.forge.core.Segment
import java.util.Calendar

private val Green = com.mpbunce.forge.ui.Palette.good

private fun km(v: Double) = Segment.formatKm(v)

/** Today-tab card: what's next in the active plan, and the way into running. */
@Composable
fun RunningCard(vm: AppViewModel) {
    val plans by vm.runPlans.collectAsState()
    val next = plans.firstOrNull { !it.isCompleted }
    Card(onClick = { vm.open(Screen.Running) }) {
        SectionLabel("Running")
        if (next?.nextSession != null) {
            val s = next.nextSession!!
            Text(s.title, fontWeight = FontWeight.SemiBold)
            Caption("${next.name} · ${s.summary}")
            Bar(next.completedCount.toDouble() / next.sessions.size, MaterialTheme.colorScheme.primary)
        } else Caption("Run plans, race results and one-off runs.")
    }
}

@Composable
fun RunningScreen(vm: AppViewModel) {
    var section by rememberSaveable { mutableStateOf("Plans") }
    Scaffold(topBar = { TopBar("Running", vm::back) }) { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).then(bottomSpace), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Segmented(listOf("Plans", "Races", "Runs"), section, { section = it })
            when (section) { "Plans" -> PlansSection(vm); "Races" -> RacesSection(vm); else -> RunsSection(vm) }
        }
    }
}

// ---- Plans ----

@Composable
fun PlansSection(vm: AppViewModel) {
    val plans by vm.runPlans.collectAsState()
    if (plans.isEmpty() && !vm.pickPlan) {
        EmptyState(androidx.compose.material.icons.Icons.Filled.DirectionsRun, "No Running Plans", "Pick a plan and Forge lines up every run.", "Add A Running Plan") { vm.pickPlan = true }
        return
    }
    if (vm.pickPlan) {
        SectionLabel("Choose a plan")
        GroupedList {
            RunPlanTemplate.all.forEachIndexed { i, t ->
                if (i > 0) GroupDivider()
                ListRow({ vm.startPlan(t); vm.pickPlan = false }) { Text(t.name, fontWeight = FontWeight.SemiBold, fontSize = 17.sp); Caption(t.summary); Caption(t.duration) }
            }
        }
        TextButton(onClick = { vm.pickPlan = false }) { Text("Cancel") }
    }
    if (plans.isNotEmpty()) GroupedList {
        plans.forEachIndexed { i, p ->
            if (i > 0) GroupDivider()
            ListRow({ vm.open(Screen.RunPlanDetail(p.id)) }) {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text(p.name, fontWeight = FontWeight.SemiBold, fontSize = 17.sp)
                    if (p.isCompleted) Text("✔ Done", color = Green) else Caption("${p.completedCount} of ${p.sessions.size}")
                }
                Bar(p.completedCount.toDouble() / maxOf(p.sessions.size, 1), if (p.isCompleted) Green else MaterialTheme.colorScheme.primary)
                p.nextSession?.let { Caption("Next: ${it.title} · ${it.summary}") }
                if (p.coveredKm > 0) Caption("${km(Math.rint(p.coveredKm * 10) / 10)} covered")
            }
        }
    }
}

@Composable
fun RunPlanScreen(vm: AppViewModel, planId: Long) {
    val plans by vm.runPlans.collectAsState()
    val plan = plans.firstOrNull { it.id == planId }
    var open by remember { mutableStateOf<RunSession?>(null) }
    var confirmDelete by remember { mutableStateOf(false) }
    if (plan == null) { Scaffold(topBar = { TopBar("Plan", vm::back) }) { Box0(it) }; return }
    Scaffold(topBar = { TopBar(plan.name, vm::back) }) { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).then(bottomSpace), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Card {
                Text("${plan.completedCount} of ${plan.sessions.size} runs done", fontWeight = FontWeight.SemiBold)
                Bar(plan.completedCount.toDouble() / maxOf(plan.sessions.size, 1), if (plan.isCompleted) Green else MaterialTheme.colorScheme.primary)
            }
            plan.sessions.groupBy { it.week }.forEach { (week, list) ->
                SectionLabel("Week $week")
                list.forEach { s ->
                    Card(onClick = { open = s }, border = if (s.id == plan.nextSession?.id) MaterialTheme.colorScheme.primary else null) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            Text(if (s.isCompleted) "✔" else "○", fontSize = 22.sp, color = if (s.isCompleted) Green else MaterialTheme.colorScheme.onSurfaceVariant)
                            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Text(s.title, fontWeight = FontWeight.Medium)
                                Caption(s.summary)
                                if (s.isTimed) Caption("${s.totalSeconds / 60} min in all")
                                if (s.isCompleted && (s.loggedKm != null || s.loggedSeconds != null)) {
                                    Caption(listOfNotNull(s.loggedKm?.let { km(it) }, s.loggedSeconds?.let { RaceTime.format(it) }).joinToString(" · "), color = Green)
                                }
                            }
                        }
                    }
                }
            }
            TextButton(onClick = { confirmDelete = true }) { Text("Delete this plan") }
        }
    }
    open?.let { s -> SessionDialog(s, { open = null }, { vm.reopenSession(s); open = null }) { k, t -> vm.completeSession(s, k, t); open = null } }
    if (confirmDelete) AlertDialog(
        onDismissRequest = { confirmDelete = false }, title = { Text("Delete ${plan.name}?") }, text = { Text("Your progress in this plan is removed. Logged races stay.") },
        confirmButton = { TextButton(onClick = { vm.deletePlan(plan); confirmDelete = false; vm.back() }) { Text("Delete") } },
        dismissButton = { TextButton(onClick = { confirmDelete = false }) { Text("Cancel") } },
    )
}

@Composable
private fun Box0(pad: androidx.compose.foundation.layout.PaddingValues) { Column(Modifier.padding(pad)) {} }

@Composable
private fun SessionDialog(s: RunSession, onDismiss: () -> Unit, onReopen: () -> Unit, onDone: (Double?, Int?) -> Unit) {
    var kmText by remember { mutableStateOf(s.loggedKm?.let { com.mpbunce.forge.core.WeightConverter.format(it) } ?: "") }
    var timeText by remember { mutableStateOf(s.loggedSeconds?.let { RaceTime.format(it) } ?: "") }
    val seconds = RaceTime.parse(timeText)
    val badTime = timeText.isNotBlank() && seconds == null
    AlertDialog(
        onDismissRequest = onDismiss, title = { Text(s.title) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                val segs = s.segments
                if (segs.size > 7) {
                    // Long interval sessions: warm-up, the repeating block in one line, cool-down.
                    segs.firstOrNull { it.kind == com.mpbunce.forge.core.SegmentKind.WarmUp }?.let { Text("• ${it.label}") }
                    Text("• ${s.summary}")
                    segs.lastOrNull { it.kind == com.mpbunce.forge.core.SegmentKind.CoolDown }?.let { Text("• ${it.label}") }
                } else segs.forEach { Text("• ${it.label}") }
                if (s.raceDistance != null) Caption("Finishing this logs your ${s.raceDistance!!.title} time as a race result.")
                if (!s.isCompleted) {
                    NumberField(kmText, { kmText = it }, "Distance run, km (optional)", Modifier.fillMaxWidth())
                    OutlinedTextField(timeText, { timeText = it }, label = { Text("Time, like 25:30 (optional)") }, singleLine = true, isError = badTime, modifier = Modifier.fillMaxWidth())
                }
            }
        },
        confirmButton = {
            if (s.isCompleted) TextButton(onClick = onReopen) { Text("Mark not done") }
            else TextButton(onClick = { onDone(kmText.toDoubleOrNull()?.takeIf { it > 0 }, seconds) }, enabled = !badTime) { Text("Mark done") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Close") } },
    )
}

// ---- Races ----

@Composable
private fun RacesSection(vm: AppViewModel) {
    val races by vm.races.collectAsState()
    var adding by remember { mutableStateOf(false) }
    RaceDistance.values().forEach { d ->
        val list = races.filter { it.distance == d }
        val best = RaceGoals.best(list)
        Card {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text(d.title, fontWeight = FontWeight.SemiBold, fontSize = 18.sp)
                Text(best?.let { RaceTime.format(it.seconds) } ?: "—", fontWeight = FontWeight.Bold)
            }
            if (best != null) Caption("Personal best · ${best.pace}")
            if (list.isEmpty()) Caption("No ${d.title} logged yet.")
            list.forEach { r ->
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) { Text(r.name.ifBlank { d.title }, maxLines = 1); Caption("${date(r.date)} · ${r.pace}") }
                    Text(RaceTime.format(r.seconds), fontWeight = FontWeight.Medium)
                    TextButton(onClick = { vm.deleteRace(r) }) { Text("✕") }
                }
            }
        }
    }
    OutlinedButton(onClick = { adding = true }, modifier = Modifier.fillMaxWidth()) { Text("＋ Log a race") }
    if (adding) RaceDialog({ adding = false }) { d, s, t, n -> vm.addRace(d, s, t, n); adding = false }
}

@Composable
private fun RaceDialog(onDismiss: () -> Unit, onSave: (RaceDistance, Int, Long, String) -> Unit) {
    var distance by remember { mutableStateOf(RaceDistance.FiveK) }
    var timeText by remember { mutableStateOf("") }
    var name by remember { mutableStateOf("") }
    var day by remember { mutableStateOf(System.currentTimeMillis()) }
    val seconds = RaceTime.parse(timeText)
    AlertDialog(
        onDismissRequest = onDismiss, title = { Text("Log a race") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Chips(RaceDistance.values().toList(), distance, { it.title }, onSelect = { distance = it })
                OutlinedTextField(timeText, { timeText = it }, label = { Text("Finish time, like 25:30 or 1:45:00") }, singleLine = true, isError = timeText.isNotBlank() && seconds == null, modifier = Modifier.fillMaxWidth())
                OutlinedTextField(name, { name = it }, label = { Text("Race name (optional)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                DateButton(day) { day = it }
                if (seconds != null) Caption(RaceTime.pace(seconds, distance.km) ?: "")
            }
        },
        confirmButton = { TextButton(onClick = { onSave(distance, seconds!!, day, name) }, enabled = seconds != null) { Text("Save") } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } },
    )
}

@Composable
private fun DateButton(value: Long, onPick: (Long) -> Unit) {
    val ctx = LocalContext.current
    OutlinedButton(onClick = {
        val c = Calendar.getInstance().also { it.timeInMillis = value }
        DatePickerDialog(ctx, { _, y, m, d -> onPick(Calendar.getInstance().also { it.set(y, m, d, 12, 0, 0) }.timeInMillis) }, c[Calendar.YEAR], c[Calendar.MONTH], c[Calendar.DAY_OF_MONTH]).show()
    }, modifier = Modifier.fillMaxWidth()) { Text("Date: ${date(value)}") }
}

// ---- One-off runs ----

@Composable
private fun RunsSection(vm: AppViewModel) {
    val runs by vm.runs.collectAsState()
    var adding by remember { mutableStateOf(false) }
    val monthAgo = System.currentTimeMillis() - 30L * 86_400_000
    val recent = runs.filter { it.date >= monthAgo }.sumOf { it.kilometres }
    Card {
        SectionLabel("Last 30 days")
        Text(km(Math.rint(recent * 10) / 10), fontSize = 30.sp, fontWeight = FontWeight.Bold)
        Caption("${runs.count { it.date >= monthAgo }} runs")
    }
    runs.forEach { r ->
        Card {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(km(r.kilometres), fontWeight = FontWeight.SemiBold)
                    Caption(listOfNotNull(date(r.date), r.seconds?.let { RaceTime.format(it) }, r.seconds?.let { RaceTime.pace(it, r.kilometres) }).joinToString(" · "))
                }
                TextButton(onClick = { vm.deleteRun(r) }) { Text("✕") }
            }
        }
    }
    if (runs.isEmpty()) Caption("Log a run outside any plan and it shows here.")
    OutlinedButton(onClick = { adding = true }, modifier = Modifier.fillMaxWidth()) { Text("＋ Log a run") }
    if (adding) RunDialog({ adding = false }) { k, s, d -> vm.addRun(k, s, d); adding = false }
}

@Composable
private fun RunDialog(onDismiss: () -> Unit, onSave: (Double, Int?, Long) -> Unit) {
    var kmText by remember { mutableStateOf("") }
    var timeText by remember { mutableStateOf("") }
    var day by remember { mutableStateOf(System.currentTimeMillis()) }
    val distance = kmText.toDoubleOrNull()?.takeIf { it > 0 }
    val seconds = RaceTime.parse(timeText)
    val badTime = timeText.isNotBlank() && seconds == null
    AlertDialog(
        onDismissRequest = onDismiss, title = { Text("Log a run") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                NumberField(kmText, { kmText = it }, "Distance, km", Modifier.fillMaxWidth())
                OutlinedTextField(timeText, { timeText = it }, label = { Text("Time, like 25:30 (optional)") }, singleLine = true, isError = badTime, modifier = Modifier.fillMaxWidth())
                DateButton(day) { day = it }
                if (distance != null && seconds != null) Caption(RaceTime.pace(seconds, distance) ?: "")
            }
        },
        confirmButton = { TextButton(onClick = { onSave(distance!!, seconds, day) }, enabled = distance != null && !badTime) { Text("Save") } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } },
    )
}

// ---- Running goals (on the Goals tab) ----

@Composable
fun RunningGoals(vm: AppViewModel) {
    val races by vm.races.collectAsState()
    SectionLabel("Running goals")
    Caption("Log races under Running. Finishing a distance and running a top-5% time tick off automatically.")
    RaceDistance.values().forEach { d ->
        val list = races.filter { it.distance == d }
        val first = RaceGoals.firstFinish(list); val hit = RaceGoals.targetHit(d, list); val best = RaceGoals.best(list)
        Card {
            GoalLine(first != null, "Finish a ${d.title}", first?.let { "Completed ${date(it.date)}" })
            GoalLine(hit != null, "${d.title} in ${RaceTime.format(d.topFiveSeconds)} (top 5%)",
                if (hit != null) "Completed ${date(hit.date)} · PB ${RaceTime.format(best!!.seconds)}" else best?.let { "PB ${RaceTime.format(it.seconds)} · ${RaceTime.format(it.seconds - d.topFiveSeconds)} to go" })
        }
    }
}

@Composable
private fun GoalLine(done: Boolean, title: String, detail: String?) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(if (done) "✔" else "○", fontSize = 22.sp, color = if (done) Green else MaterialTheme.colorScheme.onSurfaceVariant)
        Column {
            Text(title, fontWeight = FontWeight.Medium)
            if (detail != null) Caption(detail, color = if (done) Green else MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}
