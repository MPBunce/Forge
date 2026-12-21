package com.mpbunce.forge.core

import androidx.room.Entity
import androidx.room.Ignore
import androidx.room.PrimaryKey

/** How far through a set the lifter is. Tapping a set cycles: not started → done → failed → not started. */
enum class SetStatus(val raw: Int) {
    NotStarted(0), Done(1), Failed(2);

    companion object {
        fun fromRaw(raw: Int) = values().firstOrNull { it.raw == raw } ?: NotStarted
    }
}

@Entity(tableName = "exercise_set")
class ExSet {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var exerciseId: Long = 0
    var setIndex: Int = 0
    var weight: Double? = null
    var reps: Int? = null
    var isEditable: Boolean = true
    var isAmrap: Boolean = false
    var amrapTarget: Int? = null

    /** The top of a rep range the lifter set; null uses the usual top for the target. */
    var repRangeTop: Int? = null
    var statusRaw: Int = 0

    var status: SetStatus
        get() = SetStatus.fromRaw(statusRaw)
        set(v) { statusRaw = v.raw }

    val isCompleted: Boolean get() = status != SetStatus.NotStarted
    val wasSuccessful: Boolean get() = status == SetStatus.Done

    fun cycleStatus() {
        status = when (status) {
            SetStatus.NotStarted -> SetStatus.Done
            SetStatus.Done -> SetStatus.Failed
            SetStatus.Failed -> SetStatus.NotStarted
        }
    }

    /** A copy for a new cycle: same plan, nothing done. */
    fun copyFresh(): ExSet = ExSet().also {
        it.setIndex = setIndex; it.weight = weight; it.reps = reps; it.isEditable = isEditable
        it.isAmrap = isAmrap; it.amrapTarget = amrapTarget; it.repRangeTop = repRangeTop
    }

    companion object {
        fun make(
            index: Int, weight: Double? = null, reps: Int? = null, editable: Boolean = true,
            amrap: Boolean = false, amrapTarget: Int? = null, top: Int? = null,
            status: SetStatus = SetStatus.NotStarted,
        ) = ExSet().also {
            it.setIndex = index; it.weight = weight; it.reps = reps; it.isEditable = editable
            it.isAmrap = amrap; it.amrapTarget = amrapTarget; it.repRangeTop = top; it.status = status
        }
    }
}

@Entity(tableName = "exercise")
class Exercise {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var dayId: Long = 0
    var exerciseIndex: Int = 0
    var displayOrder: Int? = null
    var name: String = ""
    var canAlterSets: Boolean = true

    @Ignore var sets: MutableList<ExSet> = mutableListOf()

    val orderedSets: List<ExSet> get() = sets.sortedBy { it.setIndex }
    val completedSets: Int get() = sets.count { it.isCompleted }
    val successfulSets: Int get() = sets.count { it.wasSuccessful }
    val isFullyCompleted: Boolean get() = sets.isNotEmpty() && sets.all { it.isCompleted }

    fun copyFresh(): Exercise = Exercise().also {
        it.exerciseIndex = exerciseIndex; it.displayOrder = displayOrder; it.name = name; it.canAlterSets = canAlterSets
        it.sets = sets.map { s -> s.copyFresh() }.toMutableList()
    }

    companion object {
        fun make(index: Int, name: String, sets: List<ExSet>, canAlterSets: Boolean = true) = Exercise().also {
            it.exerciseIndex = index; it.name = name; it.canAlterSets = canAlterSets; it.sets = sets.toMutableList()
        }
    }
}

@Entity(tableName = "training_day")
class TrainingDay {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var cycleId: Long = 0
    var dayIndex: Int = 0
    var dayName: String = ""
    var completedDate: Long? = null

    @Ignore var exercises: MutableList<Exercise> = mutableListOf()

    /** Always numbered: "Day 2 · Pull", or kept as written for programs that run by the week ("Week 3 - Squat"). */
    val displayName: String
        get() = if (dayName.startsWith("Week")) dayName else "Day ${dayIndex + 1} · $dayName"

    /** The day's exercises in the order the lifter does them. */
    val ordered: List<Exercise>
        get() = exercises.sortedWith(compareBy({ it.displayOrder ?: it.exerciseIndex }, { it.exerciseIndex }))

    val totalSets: Int get() = exercises.sumOf { it.sets.size }
    val completedSets: Int get() = exercises.sumOf { it.completedSets }
    val completion: Double get() = if (totalSets > 0) completedSets.toDouble() / totalSets else 0.0
    val isFullyCompleted: Boolean get() = exercises.isNotEmpty() && exercises.all { it.isFullyCompleted }

    fun copyFresh(): TrainingDay = TrainingDay().also {
        it.dayIndex = dayIndex; it.dayName = dayName
        it.exercises = exercises.map { e -> e.copyFresh() }.toMutableList()
    }

    companion object {
        fun make(index: Int, name: String, exercises: List<TemplateExercise>) = TrainingDay().also { d ->
            d.dayIndex = index; d.dayName = name
            d.exercises = exercises.mapIndexed { i, e -> Exercise.make(i, e.name, e.sets, e.canAlterSets) }.toMutableList()
        }
    }
}

@Entity(tableName = "cycle")
class Cycle {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var startDate: Long = 0
    var template: String = ""

    /** Unit the cycle's weights were written in. Fixed at creation so changing the app's unit later doesn't reinterpret them. */
    var usesKilograms: Boolean = false

    @Ignore var days: MutableList<TrainingDay> = mutableListOf()

    val weightUnit: String get() = if (usesKilograms) "kg" else "lbs"
    val sortedDays: List<TrainingDay> get() = days.sortedBy { it.dayIndex }
    val isCompleted: Boolean get() = days.isNotEmpty() && days.all { it.completedDate != null }
    val completedDayCount: Int get() = days.count { it.completedDate != null }

    /** The first training day not yet done. */
    val nextDay: TrainingDay? get() = sortedDays.firstOrNull { it.completedDate == null }
}

/** One exercise in a template day. The program's own lifts are locked; accessories can be changed. */
class TemplateExercise(val name: String, val sets: List<ExSet>, val canAlterSets: Boolean) {
    companion object {
        fun lift(name: String, sets: List<ExSet>) = TemplateExercise(name, sets, false)
        fun accessory(name: String, count: Int, reps: Int?) = TemplateExercise(name, SetScheme.straight(count, reps), true)
    }
}

/** Puts the assembled tree back together from flat rows. */
fun assemble(cycles: List<Cycle>, days: List<TrainingDay>, exercises: List<Exercise>, sets: List<ExSet>): List<Cycle> {
    val setsByExercise = sets.groupBy { it.exerciseId }
    exercises.forEach { it.sets = (setsByExercise[it.id] ?: emptyList()).toMutableList() }
    val exByDay = exercises.groupBy { it.dayId }
    days.forEach { it.exercises = (exByDay[it.id] ?: emptyList()).toMutableList() }
    val daysByCycle = days.groupBy { it.cycleId }
    cycles.forEach { it.days = (daysByCycle[it.id] ?: emptyList()).toMutableList() }
    return cycles
}
