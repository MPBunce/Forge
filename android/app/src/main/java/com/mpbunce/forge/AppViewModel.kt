package com.mpbunce.forge

import android.app.Application
import android.Manifest
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.FitnessCenter
import androidx.compose.material.icons.filled.Settings
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import java.time.LocalDate
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.mpbunce.forge.core.Cycle
import com.mpbunce.forge.core.Goal
import com.mpbunce.forge.core.LoggedRun
import com.mpbunce.forge.core.RaceDistance
import com.mpbunce.forge.core.RaceResult
import com.mpbunce.forge.core.RunPlan
import com.mpbunce.forge.core.RunPlanTemplate
import com.mpbunce.forge.core.RunSession
import com.mpbunce.forge.core.Goals
import com.mpbunce.forge.core.DailyWorkEntry
import com.mpbunce.forge.core.DailyWorkItem
import com.mpbunce.forge.core.DailyWorkMethod
import com.mpbunce.forge.core.StepHistory
import com.mpbunce.forge.core.StepState
import com.mpbunce.forge.core.StepTracker
import com.mpbunce.forge.core.ExSet
import com.mpbunce.forge.core.Exercise
import com.mpbunce.forge.core.LastWeight
import com.mpbunce.forge.core.PersonalBests
import com.mpbunce.forge.core.Progression
import com.mpbunce.forge.core.SetScheme
import com.mpbunce.forge.core.SetStatus
import com.mpbunce.forge.core.Settings
import com.mpbunce.forge.core.Template
import com.mpbunce.forge.core.TrainingDay
import com.mpbunce.forge.core.WeightConverter
import com.mpbunce.forge.core.assemble
import com.mpbunce.forge.data.ForgeDatabase
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

enum class Tab(val title: String, val icon: androidx.compose.ui.graphics.vector.ImageVector) {
    Today("Today", androidx.compose.material.icons.Icons.Filled.CalendarMonth),
    Cycles("Training", androidx.compose.material.icons.Icons.Filled.FitnessCenter),
    Progress("Progress", androidx.compose.material.icons.Icons.Filled.BarChart),
    Settings("Settings", androidx.compose.material.icons.Icons.Filled.Settings),
}

sealed interface Screen {
    data class Workout(val dayId: Long) : Screen
    data class CycleDetail(val cycleId: Long) : Screen
    data class Lift(val name: String) : Screen
    object NewCycle : Screen
    object DailyWork : Screen
    object EditGoal : Screen
    object Running : Screen
    data class RunPlanDetail(val planId: Long) : Screen
    object Settings : Screen
}

/** What finishing a workout earned. */
class Summary(val dayName: String, val sets: Int, val volume: Double, val unit: String, val prs: List<String>)

class AppViewModel(app: Application) : AndroidViewModel(app) {
    private val dao = ForgeDatabase.get(app).dao()
    private val sp = app.getSharedPreferences("forge", Context.MODE_PRIVATE)

    var tab by mutableStateOf(Tab.Today)
    var screens by mutableStateOf(listOf<Screen>())
        private set
    var message by mutableStateOf<String?>(null)
    var summary by mutableStateOf<Summary?>(null)

    /** When the current rest ends (epoch ms), or 0. */
    var restEnd by mutableStateOf(0L)
    var restTotal by mutableStateOf(0)

    /** Training tab: which list is showing, and whether the run-plan picker is open. */
    var trainingKind by mutableStateOf("Strength")
    var pickPlan by mutableStateOf(false)

    /** The quote screen shows on first launch only. */
    var showSplash by mutableStateOf(!sp.getBoolean("hasSeenSplash", false))
    fun dismissSplash() { sp.edit().putBoolean("hasSeenSplash", true).apply(); showSplash = false }

    // ---- Running ----

    /** Plans with their sessions in order. Fresh objects each time so a change to one session still shows. */
    val runPlans: StateFlow<List<RunPlan>> = combine(dao.runPlans(), dao.runSessions()) { plans, sessions ->
        plans.map { p -> RunPlan().also { it.id = p.id; it.name = p.name; it.startDate = p.startDate; it.sessions = sessions.filter { s -> s.planId == p.id } } }
    }.stateIn(viewModelScope, SharingStarted.Eagerly, emptyList())
    val races: StateFlow<List<RaceResult>> = dao.races().stateIn(viewModelScope, SharingStarted.Eagerly, emptyList())
    val runs: StateFlow<List<LoggedRun>> = dao.runs().stateIn(viewModelScope, SharingStarted.Eagerly, emptyList())

    fun startPlan(t: RunPlanTemplate) {
        viewModelScope.launch {
            val id = dao.insert(RunPlan().also { it.name = t.name; it.startDate = System.currentTimeMillis() })
            dao.insertSessions(t.make().onEach { it.planId = id })
        }
    }

    fun deletePlan(p: RunPlan) { viewModelScope.launch { dao.deleteSessionsOf(p.id); dao.delete(p) } }

    /** Ticks a session off. A finished race session with a time also logs the race result. */
    fun completeSession(s: RunSession, km: Double?, seconds: Int?) {
        viewModelScope.launch {
            val now = System.currentTimeMillis()
            s.completedDate = now; s.loggedKm = km; s.loggedSeconds = seconds
            dao.update(s)
            val race = s.raceDistance
            if (race != null && seconds != null) dao.insert(RaceResult().also { it.distance = race; it.seconds = seconds; it.date = now; it.name = s.title })
        }
    }

    fun reopenSession(s: RunSession) { viewModelScope.launch { s.completedDate = null; s.loggedKm = null; s.loggedSeconds = null; dao.update(s) } }

    fun addRace(distance: RaceDistance, seconds: Int, date: Long, name: String) {
        viewModelScope.launch { dao.insert(RaceResult().also { it.distance = distance; it.seconds = seconds; it.date = date; it.name = name.trim() }) }
    }
    fun deleteRace(r: RaceResult) { viewModelScope.launch { dao.delete(r) } }

    fun addRun(km: Double, seconds: Int?, date: Long) {
        viewModelScope.launch { dao.insert(LoggedRun().also { it.kilometres = km; it.seconds = seconds; it.date = date }) }
    }
    fun deleteRun(r: LoggedRun) { viewModelScope.launch { dao.delete(r) } }

    // ---- Progress: goals ----

    val goals: StateFlow<List<Goal>> = dao.goals().stateIn(viewModelScope, SharingStarted.Eagerly, emptyList())
    /** The goal being edited by the goal form; null for a new one. */
    var editingGoal: Goal? = null

    /** First visit: seed the starter goals. Every visit: tick off lift goals the logged sets have reached. */
    fun syncGoals() {
        viewModelScope.launch {
            if (dao.goalCount() == 0) Goals.defaults().forEach { dao.insert(it) }
            else Goals.reached(goals.value, cycles.value).forEach { (g, date) -> g.isCompleted = true; g.completionDate = date; dao.update(g) }
        }
    }

    fun saveGoal(goal: Goal?, text: String, lift: String?, targetLbs: Double?) {
        viewModelScope.launch {
            val g = goal ?: Goal().also { it.sortOrder = goals.value.size }
            g.text = text.trim(); g.autoLift = if (targetLbs != null) lift else null; g.targetLbs = if (lift != null) targetLbs else null
            if (g.id == 0L) dao.insert(g) else dao.update(g)
        }
    }

    fun toggleGoal(g: Goal) {
        viewModelScope.launch { g.isCompleted = !g.isCompleted; g.completionDate = if (g.isCompleted) System.currentTimeMillis() else null; dao.update(g) }
    }

    fun deleteGoal(g: Goal) { viewModelScope.launch { dao.delete(g) } }

    // ---- Today: daily work and steps ----

    /** Today as an epoch day; refreshed when the app comes back, so logs roll over at midnight. */
    var today by mutableStateOf(LocalDate.now().toEpochDay())

    val dailyItems: StateFlow<List<DailyWorkItem>> = dao.dailyItems().stateIn(viewModelScope, SharingStarted.Eagerly, emptyList())
    val dailyEntries: StateFlow<List<DailyWorkEntry>> = dao.dailyEntries().stateIn(viewModelScope, SharingStarted.Eagerly, emptyList())

    fun addDailyItem(name: String, method: DailyWorkMethod, reps: Int, setCount: Int) {
        viewModelScope.launch {
            dao.insert(DailyWorkItem().also {
                it.name = name.trim(); it.method = method; it.reps = reps; it.setCount = setCount
                it.sortOrder = dailyItems.value.size; it.createdAt = System.currentTimeMillis()
            })
        }
    }

    fun saveDailyItem(item: DailyWorkItem, name: String, method: DailyWorkMethod, reps: Int, setCount: Int) {
        viewModelScope.launch { item.name = name.trim(); item.method = method; item.reps = reps; item.setCount = setCount; dao.update(item) }
    }

    fun deleteDailyItem(item: DailyWorkItem) {
        viewModelScope.launch { dao.deleteEntriesOf(item.id); dao.delete(item) }
    }

    /** Swaps an item with its neighbour: -1 moves it up the list, +1 down. */
    fun moveDailyItem(item: DailyWorkItem, delta: Int) {
        val list = dailyItems.value
        val i = list.indexOfFirst { it.id == item.id }
        val j = i + delta
        if (i < 0 || j !in list.indices) return
        val reordered = list.toMutableList().also { it[i] = list[j]; it[j] = list[i] }
        viewModelScope.launch {
            // Renumber the whole list, so older rows that shared an order still end up in the order shown.
            reordered.forEachIndexed { index, it -> if (it.sortOrder != index) { it.sortOrder = index; dao.update(it) } }
        }
    }

    fun dailyReps(item: DailyWorkItem): Int = dailyEntries.value.firstOrNull { it.itemId == item.id && it.day == today }?.reps ?: 0

    fun setDailyReps(item: DailyWorkItem, total: Int) {
        val reps = total.coerceIn(0, 10_000)
        viewModelScope.launch {
            val existing = dao.dailyEntry(item.id, today)
            when {
                existing != null -> { existing.reps = reps; dao.update(existing) }
                reps > 0 -> dao.insert(DailyWorkEntry().also { it.itemId = item.id; it.day = today; it.reps = reps })
            }
        }
    }

    enum class StepStatus { Unknown, NeedsPermission, NoSensor, Ready }

    var stepStatus by mutableStateOf(StepStatus.Unknown)
    var stepsToday by mutableStateOf(0)
    var stepWeek by mutableStateOf(List(7) { 0 })
    var stepGoal by mutableStateOf(sp.getInt("stepGoal", 10_000))
    /** Set by the activity: shows the system permission prompt for step counting. */
    var askForSteps: (() -> Unit)? = null

    fun saveStepGoal(goal: Int) { stepGoal = goal.coerceIn(1000, 100_000); sp.edit().putInt("stepGoal", stepGoal).apply() }

    fun onResume() { today = LocalDate.now().toEpochDay(); refreshSteps() }

    /** Reads the phone's step counter once and folds it into today's total. */
    fun refreshSteps() {
        val ctx = getApplication<Application>()
        val sensors = ctx.getSystemService(Context.SENSOR_SERVICE) as SensorManager
        val sensor = sensors.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        if (sensor == null) { stepStatus = StepStatus.NoSensor; return }
        if (Build.VERSION.SDK_INT >= 29 && ctx.checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION) != PackageManager.PERMISSION_GRANTED) {
            stepStatus = StepStatus.NeedsPermission; return
        }
        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                sensors.unregisterListener(this)
                applyStepReading(event.values[0].toLong())
            }
            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }
        sensors.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_NORMAL)
    }

    private fun applyStepReading(reading: Long) {
        val day = LocalDate.now().toEpochDay()
        val prev = StepState(sp.getLong("stepDay", -1), sp.getLong("stepBase", 0), sp.getLong("stepLast", -1), sp.getInt("stepToday", 0))
        val next = StepTracker.update(prev, reading, day)
        val history = StepHistory.decode(sp.getString("stepHist", null)).toMutableMap().also { it[day] = next.today }
        sp.edit().putLong("stepDay", next.day).putLong("stepBase", next.baseline).putLong("stepLast", next.lastReading)
            .putInt("stepToday", next.today).putString("stepHist", StepHistory.encode(history, day)).apply()
        stepsToday = next.today
        stepWeek = StepHistory.week(history, day)
        stepStatus = StepStatus.Ready
    }

    fun open(s: Screen) { screens = screens + s }
    fun back() { screens = screens.dropLast(1) }

    private val _settings = MutableStateFlow(readSettings())
    val settings: StateFlow<Settings> = _settings

    private fun readSettings() = Settings(
        usesKilograms = sp.getBoolean("kg", false), restSeconds = sp.getInt("rest", 120),
        smallestPlateLbs = sp.getFloat("plateLbs", 2.5f).toDouble(), smallestPlateKg = sp.getFloat("plateKg", 1.25f).toDouble(),
        barbellLbs = sp.getFloat("barLbs", 45f).toDouble(), barbellKg = sp.getFloat("barKg", 20f).toDouble(),
        benchMax = sp.getFloat("bench", 100f).toDouble(), squatMax = sp.getFloat("squat", 135f).toDouble(),
        deadliftMax = sp.getFloat("deadlift", 135f).toDouble(), pressMax = sp.getFloat("press", 100f).toDouble(),
    )

    fun updateSettings(s: Settings) {
        sp.edit().putBoolean("kg", s.usesKilograms).putInt("rest", s.restSeconds)
            .putFloat("plateLbs", s.smallestPlateLbs.toFloat()).putFloat("plateKg", s.smallestPlateKg.toFloat())
            .putFloat("barLbs", s.barbellLbs.toFloat()).putFloat("barKg", s.barbellKg.toFloat())
            .putFloat("bench", s.benchMax.toFloat()).putFloat("squat", s.squatMax.toFloat())
            .putFloat("deadlift", s.deadliftMax.toFloat()).putFloat("press", s.pressMax.toFloat()).apply()
        _settings.value = s
    }

    val cycles: StateFlow<List<Cycle>> = combine(dao.cycles(), dao.days(), dao.exercises(), dao.sets()) { c, d, e, s ->
        // Fresh Cycle objects every time: a change to just the sets table must still look like a new value to the StateFlow.
        val fresh = c.map { old -> Cycle().also { it.id = old.id; it.startDate = old.startDate; it.template = old.template; it.usesKilograms = old.usesKilograms } }
        assemble(fresh, d, e, s)
    }.stateIn(viewModelScope, SharingStarted.Eagerly, emptyList())

    fun day(id: Long): TrainingDay? = cycles.value.flatMap { it.days }.firstOrNull { it.id == id }
    fun cycleOf(day: TrainingDay): Cycle? = cycles.value.firstOrNull { it.id == day.cycleId }

    /** The cycle being worked through: the newest one that isn't finished. */
    val activeCycle: Cycle? get() = cycles.value.firstOrNull { !it.isCompleted }

    fun startCycle(template: Template) {
        viewModelScope.launch {
            val c = template.createCycle(_settings.value.trainingMaxes)
            c.id = dao.insert(c)
            for (d in c.days) {
                d.cycleId = c.id; d.id = dao.insert(d)
                for (e in d.exercises) {
                    e.dayId = d.id; e.id = dao.insert(e)
                    for (s in e.sets) { s.exerciseId = e.id; s.id = dao.insert(s) }
                }
            }
            message = "Started ${template.name}"
            screens = emptyList(); tab = Tab.Today
        }
    }

    fun deleteCycle(c: Cycle) {
        viewModelScope.launch {
            dao.deleteSetsOfCycle(c.id); dao.deleteExercisesOfCycle(c.id); dao.deleteDaysOfCycle(c.id); dao.deleteCycle(c.id)
        }
    }

    // region Logging

    fun saveSet(s: ExSet) { viewModelScope.launch { dao.update(s) } }

    /** Tapping a set: not started → done → failed → not started. A set with no weight starts from the last one used. */
    fun tapSet(s: ExSet, e: Exercise, cycle: Cycle) {
        val wasNotStarted = s.status == SetStatus.NotStarted
        if (wasNotStarted) {
            if (s.weight == null && !(com.mpbunce.forge.core.Bodyweight.isBodyweight(e.name))) s.weight = suggestedWeight(e, cycle)
            if (s.reps == null) s.reps = s.amrapTarget
        }
        s.cycleStatus()
        saveSet(s)
        if (s.status == SetStatus.Done && _settings.value.restSeconds > 0) {
            restTotal = _settings.value.restSeconds; restEnd = System.currentTimeMillis() + restTotal * 1000L
        }
    }

    fun skipRest() { restEnd = 0 }
    fun addRest(seconds: Int) { restEnd += seconds * 1000L; restTotal += seconds }

    /** Where this lift left off: the last weight used, plus a step when the last session earned it. */
    fun suggestedWeight(e: Exercise, cycle: Cycle): Double? {
        val last = LastWeight.lastSession(e, cycles.value, cycle.usesKilograms) ?: return null
        val mode = Progression.mode(e, cycle.template)
        val step = if (cycle.usesKilograms) 2.5 else 5.0
        return if (mode != null && Progression.earnedIncrease(last.sets, mode)) last.weight + step else last.weight
    }

    fun addSet(e: Exercise) {
        viewModelScope.launch {
            val last = e.orderedSets.lastOrNull()
            val s = ExSet.make(e.sets.size, weight = last?.weight, reps = last?.reps, amrap = last?.isAmrap ?: false,
                amrapTarget = last?.amrapTarget, top = last?.repRangeTop)
            s.exerciseId = e.id; s.id = dao.insert(s)
        }
    }

    fun deleteSet(e: Exercise, s: ExSet) {
        viewModelScope.launch {
            dao.delete(s)
            e.orderedSets.filter { it.id != s.id }.forEachIndexed { i, x -> x.setIndex = i }
            dao.updateSets(e.sets.filter { it.id != s.id })
        }
    }

    fun addExercise(day: TrainingDay, name: String, sets: Int, reps: Int) {
        viewModelScope.launch {
            val e = Exercise.make(day.exercises.size, name.trim(), SetScheme.straight(sets, reps))
            e.dayId = day.id; e.id = dao.insert(e)
            for (s in e.sets) { s.exerciseId = e.id; dao.insert(s) }
        }
    }

    fun deleteExercise(e: Exercise) {
        viewModelScope.launch { dao.deleteSetsOf(e.id); dao.delete(e) }
    }

    /** Marks the day done and works out what it earned. */
    fun finish(day: TrainingDay) {
        val cycle = cycleOf(day) ?: return
        viewModelScope.launch {
            val prior = cycles.value
            val ids = day.exercises.flatMap { it.sets }.map { it.id }.toSet()
            val prs = day.ordered.mapNotNull { e ->
                val previous = PersonalBests.best(e.name, prior, excluding = ids)
                PersonalBests.newBest(e.name, e.sets, cycle.usesKilograms, previous)?.let { s ->
                    "${PersonalBests.split(e.name).first}: ${WeightConverter.format(s.weight ?: 0.0)} × ${s.reps}"
                }
            }
            val done = day.exercises.flatMap { it.sets }.filter { it.status == SetStatus.Done }
            day.completedDate = System.currentTimeMillis()
            dao.update(day)
            summary = Summary(day.displayName, done.size, done.sumOf { (it.weight ?: 0.0) * (it.reps ?: 0) }, cycle.weightUnit, prs)
            restEnd = 0
        }
    }

    fun reopen(day: TrainingDay) {
        viewModelScope.launch { day.completedDate = null; dao.update(day) }
    }

    // endregion
}
