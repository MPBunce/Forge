package com.mpbunce.forge.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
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
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.forge.AppViewModel
import com.mpbunce.forge.Screen
import com.mpbunce.forge.core.DailyWorkItem
import com.mpbunce.forge.core.DailyWorkMethod
import java.time.LocalDate

private val Green = com.mpbunce.forge.ui.Palette.good

// ---- Steps ----

@Composable
fun StepsCard(vm: AppViewModel) {
    val goal = vm.stepGoal
    Card {
        SectionLabel("Steps")
        when (vm.stepStatus) {
            AppViewModel.StepStatus.Unknown -> Caption("Reading your steps…")
            AppViewModel.StepStatus.NoSensor -> Caption("This phone has no step sensor, so Forge can't count steps here.")
            AppViewModel.StepStatus.NeedsPermission -> {
                Caption("Forge counts steps with your phone's step sensor. Android asks first because it files this under physical activity. Nothing leaves your phone.")
                OutlinedButton(onClick = { vm.askForSteps?.invoke() }, modifier = Modifier.fillMaxWidth()) { Text("Allow step counting") }
            }
            AppViewModel.StepStatus.Ready -> {
                val steps = vm.stepsToday
                val done = steps >= goal
                Row(verticalAlignment = Alignment.Bottom) {
                    Text("%,d".format(steps), fontSize = 34.sp, fontWeight = FontWeight.Bold)
                    Text("  / %,d steps".format(goal), Modifier.padding(bottom = 6.dp), color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Box(Modifier.weight(1f))
                    if (done) Text("✔", color = Green, fontSize = 22.sp)
                }
                Bar(steps.toDouble() / goal, if (done) Green else MaterialTheme.colorScheme.primary)
                WeekChart(vm.stepWeek, goal, vm.today)
                if (steps == 0) Caption("No steps counted yet today. Counting starts from your first look at this screen, then keeps adding.")
            }
        }
    }
}

@Composable
private fun WeekChart(week: List<Int>, goal: Int, today: Long) {
    val bar = MaterialTheme.colorScheme.primary.copy(alpha = 0.6f)
    val rule = MaterialTheme.colorScheme.onSurfaceVariant
    val top = maxOf(goal, week.maxOrNull() ?: 0).toFloat()
    Canvas(Modifier.fillMaxWidth().height(90.dp)) {
        val slot = size.width / week.size
        val barWidth = slot * 0.6f
        week.forEachIndexed { i, steps ->
            val h = size.height * (steps / top)
            drawRoundRect(if (steps >= goal) Green else bar, Offset(i * slot + (slot - barWidth) / 2, size.height - h), Size(barWidth, h), CornerRadius(6f, 6f))
        }
        val y = size.height * (1 - goal / top)
        drawLine(rule, Offset(0f, y), Offset(size.width, y), strokeWidth = 2f, pathEffect = PathEffect.dashPathEffect(floatArrayOf(12f, 10f)))
    }
    Row(Modifier.fillMaxWidth()) {
        week.indices.forEach { i ->
            val label = LocalDate.ofEpochDay(today - 6 + i).dayOfWeek.name.first().toString()
            Text(label, Modifier.weight(1f), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        }
    }
}

// ---- Daily work ----

@Composable
fun DailyWorkCard(vm: AppViewModel) {
    val items by vm.dailyItems.collectAsState()
    val entries by vm.dailyEntries.collectAsState()
    // Read here, so the card below sees a new map whenever reps change and is not skipped.
    val repsToday = entries.filter { it.day == vm.today }.associate { it.itemId to it.reps }
    var logging by remember { mutableStateOf<DailyWorkItem?>(null) }
    Card {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            SectionLabel("Daily work", Modifier.weight(1f))
            if (items.isNotEmpty()) TextButton(onClick = { vm.open(Screen.DailyWork) }) { Text("Edit") }
        }
        if (items.isEmpty()) {
            Caption("Add bodyweight work you do every day, like push-ups or chin-ups, and log reps as you go.")
            OutlinedButton(onClick = { vm.open(Screen.DailyWork) }, modifier = Modifier.fillMaxWidth()) { Text("Set up daily work") }
        } else items.forEach { item ->
            val reps = repsToday[item.id] ?: 0
            val done = reps >= item.dailyTarget
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(Modifier.weight(1f).clickable { logging = item }, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text(if (done) "✔" else "○", fontSize = 22.sp, color = if (done) Green else MaterialTheme.colorScheme.onSurfaceVariant)
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(item.name, fontWeight = FontWeight.Medium)
                        Caption(item.prescription)
                        Bar(reps.toDouble() / maxOf(item.dailyTarget, 1), if (done) Green else MaterialTheme.colorScheme.primary)
                    }
                    Text("$reps/${item.dailyTarget}", Modifier.width(60.dp), fontSize = 14.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = androidx.compose.ui.text.style.TextAlign.End)
                }
                OutlinedButton(onClick = { vm.setDailyReps(item, reps + item.quickAddAmount) }, modifier = Modifier.width(60.dp), contentPadding = androidx.compose.foundation.layout.PaddingValues(0.dp)) { Text("+${item.quickAddAmount}") }
            }
        }
    }
    logging?.let { item -> LogRepsDialog(item, repsToday[item.id] ?: 0, { logging = null }) { vm.setDailyReps(item, it); logging = null } }
}

/** Set today's exact rep count for one item (for corrections or bigger chunks). */
@Composable
private fun LogRepsDialog(item: DailyWorkItem, current: Int, onDismiss: () -> Unit, onSave: (Int) -> Unit) {
    var text by remember(item.id) { mutableStateOf(current.toString()) }
    val reps = text.toIntOrNull() ?: 0
    AlertDialog(
        onDismissRequest = onDismiss, title = { Text(item.name) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                NumberField(text, { text = it }, "Reps today", Modifier.fillMaxWidth(), decimal = false)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf(1, 5, 10, item.quickAddAmount).distinct().forEach { n ->
                        OutlinedButton(onClick = { text = (reps + n).toString() }) { Text("+$n") }
                    }
                }
                Caption("Target: ${item.prescription}")
            }
        },
        confirmButton = { TextButton(onClick = { onSave(reps) }) { Text("Save") } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } },
    )
}

/** Add, edit, reorder and remove daily-work items. */
@Composable
fun DailyWorkScreen(vm: AppViewModel) {
    val items by vm.dailyItems.collectAsState()
    var editing by remember { mutableStateOf<DailyWorkItem?>(null) }
    var adding by remember { mutableStateOf(false) }
    var removing by remember { mutableStateOf<DailyWorkItem?>(null) }
    val presets = DailyWorkItem.presets.filter { p -> items.none { it.name == p.name } }
    Scaffold(topBar = { TopBar("Daily work", vm::back) }) { pad ->
        Column(Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState()).then(bottomSpace), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Card {
                SectionLabel("Your daily work")
                if (items.isEmpty()) Caption("Nothing yet. Add a preset or your own exercise below.")
                items.forEachIndexed { i, item ->
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f).clickable { editing = item }) { Text(item.name); Caption(item.prescription) }
                        TextButton(onClick = { vm.moveDailyItem(item, -1) }, enabled = i > 0) { Text("▲") }
                        TextButton(onClick = { vm.moveDailyItem(item, 1) }, enabled = i < items.size - 1) { Text("▼") }
                        TextButton(onClick = { removing = item }) { Text("✕") }
                    }
                }
                if (items.isNotEmpty()) Caption("Tap an exercise to change its method or target.")
            }
            Card {
                SectionLabel("Add")
                presets.forEach { p ->
                    Row(Modifier.fillMaxWidth().clickable { vm.addDailyItem(p.name, p.method, p.reps, 5) }.padding(vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text("＋  ${p.name}", Modifier.weight(1f)); Caption("${p.reps} reps/day")
                    }
                }
                OutlinedButton(onClick = { adding = true }, modifier = Modifier.fillMaxWidth()) { Text("Custom exercise…") }
            }
        }
    }
    if (adding) ItemFormDialog(null, { adding = false }) { name, method, reps, sets -> vm.addDailyItem(name, method, reps, sets); adding = false }
    editing?.let { item -> ItemFormDialog(item, { editing = null }) { name, method, reps, sets -> vm.saveDailyItem(item, name, method, reps, sets); editing = null } }
    removing?.let { item ->
        AlertDialog(
            onDismissRequest = { removing = null }, title = { Text("Remove ${item.name}?") },
            text = { Text("Its logged reps are removed too.") },
            confirmButton = { TextButton(onClick = { vm.deleteDailyItem(item); removing = null }) { Text("Remove") } },
            dismissButton = { TextButton(onClick = { removing = null }) { Text("Cancel") } },
        )
    }
}

@Composable
private fun ItemFormDialog(initial: DailyWorkItem?, onDismiss: () -> Unit, onSave: (String, DailyWorkMethod, Int, Int) -> Unit) {
    var name by remember { mutableStateOf(initial?.name ?: "") }
    var method by remember { mutableStateOf(initial?.method ?: DailyWorkMethod.TotalReps) }
    var reps by remember { mutableStateOf(initial?.reps ?: 50) }
    var sets by remember { mutableStateOf(initial?.setCount ?: 5) }
    AlertDialog(
        onDismissRequest = onDismiss, title = { Text(if (initial == null) "New exercise" else "Edit exercise") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                OutlinedTextField(name, { name = it }, label = { Text("Exercise name") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                Chips(DailyWorkMethod.values().toList(), method, { it.title }, { new ->
                    // Keep the day's total when switching, so 50 reps becomes 5 × 10, not 5 × 50.
                    reps = new.repsKeepingTotalOf(method, reps, sets); method = new
                })
                Caption(when (method) {
                    DailyWorkMethod.TotalReps -> "Hit a total number of reps, spread through the day however you like."
                    DailyWorkMethod.Ladder -> "Do 1 rep, then 2, then 3, up to the peak rung."
                    DailyWorkMethod.Sets -> "A fixed number of sets, spread through the day."
                })
                Stepper(when (method) { DailyWorkMethod.TotalReps -> "Reps per day"; DailyWorkMethod.Ladder -> "Peak rung"; DailyWorkMethod.Sets -> "Reps per set" }, reps, 1..1000) { reps = it }
                if (method == DailyWorkMethod.Sets) Stepper("Sets", sets, 1..50) { sets = it }
            }
        },
        confirmButton = { TextButton(onClick = { onSave(name, method, reps, sets) }, enabled = name.isNotBlank()) { Text("Save") } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } },
    )
}

@Composable
private fun Stepper(label: String, value: Int, range: IntRange, onChange: (Int) -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(label, Modifier.weight(1f))
        TextButton(onClick = { onChange((value - 1).coerceIn(range)) }) { Text("−") }
        Text("$value", Modifier.width(44.dp), fontWeight = FontWeight.Medium, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        TextButton(onClick = { onChange((value + 1).coerceIn(range)) }) { Text("+") }
    }
}
