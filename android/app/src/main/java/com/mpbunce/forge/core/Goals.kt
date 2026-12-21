package com.mpbunce.forge.core

import androidx.room.Entity
import androidx.room.PrimaryKey

/** A strength goal. Lift goals tick themselves off from logged sets; the rest you tick yourself. */
@Entity(tableName = "goal")
class Goal {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var text: String = ""
    var isCompleted: Boolean = false
    var completionDate: Long? = null
    var sortOrder: Int = 0
    /** A lift name from [Goals.lifts], or [Goals.TOTAL]. Null for goals you tick yourself. */
    var autoLift: String? = null
    var targetLbs: Double? = null

    val isAutoTracked: Boolean get() = autoLift != null && targetLbs != null
}

object Goals {
    const val TOTAL = "Total"
    val lifts = listOf("Squat", "Bench Press", "Deadlift", "Overhead Press")
    val totalLifts = listOf("Squat", "Bench Press", "Deadlift")

    /** Names programs use for each lift, as [PersonalBests.key] values. */
    private val aliases = mapOf(
        "Squat" to setOf("squat"),
        "Bench Press" to setOf("benchpress", "bench"),
        "Deadlift" to setOf("deadlift"),
        "Overhead Press" to setOf("overheadpress", "press", "ohp"),
    )

    fun matches(lift: String, exerciseName: String) = PersonalBests.key(exerciseName) in (aliases[lift] ?: setOf(PersonalBests.key(lift)))

    fun defaults(): List<Goal> = listOf(
        Triple("135lbs OHP", "Overhead Press", 135.0), Triple("225lbs Bench", "Bench Press", 225.0),
        Triple("315lbs Squat", "Squat", 315.0), Triple("405lbs Deadlift", "Deadlift", 405.0),
        Triple("1000lbs total (squat + bench + deadlift)", TOTAL, 1000.0),
        Triple("Sub 6-minute mile", null, null), Triple("60s dead hang", null, null),
        Triple("Bodyweight farmers walk for 100m", null, null),
    ).mapIndexed { i, (text, lift, lbs) -> Goal().also { it.text = text; it.sortOrder = i; it.autoLift = lift; it.targetLbs = lbs } }

    class Hit(val lbs: Double, val date: Long?)

    /** The heaviest completed set of one lift, in pounds, and when it was done. */
    fun bestSet(lift: String, cycles: List<Cycle>): Hit? {
        var best: Hit? = null
        for (c in cycles) for (d in c.days) for (e in d.exercises) {
            if (!matches(lift, e.name)) continue
            for (s in e.sets) {
                val w = s.weight ?: continue
                if (s.status != SetStatus.Done || w <= 0 || (s.reps ?: 0) <= 0) continue
                val lbs = if (c.usesKilograms) WeightConverter.kgToLbs(w) else w
                if (lbs > (best?.lbs ?: 0.0)) best = Hit(lbs, d.completedDate)
            }
        }
        return best
    }

    /** Progress toward a goal: one lift, or the sum of the three for the total. */
    fun progress(goal: Goal, cycles: List<Cycle>): Hit? {
        val lift = goal.autoLift ?: return null
        if (lift != TOTAL) return bestSet(lift, cycles)
        val bests = totalLifts.mapNotNull { bestSet(it, cycles) }
        if (bests.isEmpty()) return null
        return Hit(bests.sumOf { it.lbs }, bests.mapNotNull { it.date }.maxOrNull())
    }

    /** Goals the logged sets have reached. It never unticks: that stays your call. */
    fun reached(goals: List<Goal>, cycles: List<Cycle>): List<Pair<Goal, Long>> = goals.mapNotNull { g ->
        val target = g.targetLbs
        if (g.isCompleted || target == null) return@mapNotNull null
        val hit = progress(g, cycles) ?: return@mapNotNull null
        val allThree = g.autoLift != TOTAL || totalLifts.all { bestSet(it, cycles) != null }
        if (hit.lbs >= target && allThree) g to (hit.date ?: System.currentTimeMillis()) else null
    }
}

/** Estimated one-rep max after each finished workout, for the progress chart. */
object LiftChart {
    class Point(val date: Long, val oneRepMax: Double)

    fun points(lift: String, cycles: List<Cycle>, kilograms: Boolean): List<Point> {
        val out = mutableListOf<Point>()
        for (c in cycles) for (d in c.days) {
            val done = d.completedDate ?: continue
            var top = 0.0
            for (e in d.exercises) {
                if (!Goals.matches(lift, e.name)) continue
                for (s in e.sets) {
                    val w = s.weight ?: continue; val r = s.reps ?: continue
                    if (s.status != SetStatus.Done || w <= 0 || r <= 0) continue
                    val shown = if (c.usesKilograms == kilograms) w else if (kilograms) WeightConverter.lbsToKg(w) else WeightConverter.kgToLbs(w)
                    top = maxOf(top, PersonalBests.estimatedMax(shown, r))
                }
            }
            if (top > 0) out += Point(done, top)
        }
        return out.sortedBy { it.date }
    }
}
