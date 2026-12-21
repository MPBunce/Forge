package com.mpbunce.forge

import android.app.Application
import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.mpbunce.forge.core.Cycle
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

enum class Tab(val title: String, val icon: String) { Today("Today", "🏋️"), Cycles("Cycles", "🔁"), Progress("Progress", "📈") }

sealed interface Screen {
    data class Workout(val dayId: Long) : Screen
    data class CycleDetail(val cycleId: Long) : Screen
    data class Lift(val name: String) : Screen
    object NewCycle : Screen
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
