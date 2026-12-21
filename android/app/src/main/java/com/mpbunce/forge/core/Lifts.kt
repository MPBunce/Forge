package com.mpbunce.forge.core

import java.util.Locale
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min

// region Units

object WeightConverter {
    fun lbsToKg(lbs: Double) = lbs / 2.20462
    fun kgToLbs(kg: Double) = kg * 2.20462

    /** "65", "67.5", "1.25": up to two decimals, no trailing zeros. */
    fun format(weight: Double): String {
        val s = String.format(Locale.US, "%.2f", weight)
        return s.trimEnd('0').trimEnd('.')
    }

    fun roundToAppropriateIncrement(weight: Double, kilograms: Boolean): Double =
        if (kilograms) Math.rint(weight / 2.5) * 2.5 else floor(weight / 5.0) * 5.0
}

/** Rounds to weights that can actually be loaded: down to a multiple of two of the smallest plate, never under the bar. */
class WeightRounding(smallestPlate: Double, val barbell: Double) {
    val increment: Double = max(smallestPlate * 2, 0.01)

    fun round(weight: Double): Double {
        val loadable = floor((weight + 1e-6) / increment) * increment
        return max(barbell, Math.rint(loadable * 100) / 100)
    }

    companion object {
        val plateOptionsLbs = listOf(1.25, 2.5, 5.0)
        val plateOptionsKg = listOf(0.5, 1.25, 2.5)
        val barbellOptionsLbs = listOf(25.0, 35.0, 45.0, 55.0)
        val barbellOptionsKg = listOf(10.0, 15.0, 20.0, 25.0)
    }
}

/** The lifter's settings. Training maxes are stored in pounds whatever the display unit. */
data class Settings(
    val usesKilograms: Boolean = false,
    val restSeconds: Int = 120,
    val smallestPlateLbs: Double = 2.5,
    val smallestPlateKg: Double = 1.25,
    val barbellLbs: Double = 45.0,
    val barbellKg: Double = 20.0,
    val benchMax: Double = 100.0,
    val squatMax: Double = 135.0,
    val deadliftMax: Double = 135.0,
    val pressMax: Double = 100.0,
) {
    val unit: String get() = if (usesKilograms) "kg" else "lbs"
    val rounding: WeightRounding
        get() = if (usesKilograms) WeightRounding(smallestPlateKg, barbellKg) else WeightRounding(smallestPlateLbs, barbellLbs)
    val smallestPlate: Double get() = if (usesKilograms) smallestPlateKg else smallestPlateLbs
    val bar: Double get() = if (usesKilograms) barbellKg else barbellLbs

    /** Weight to add per step when bumping a lift. */
    val step: Double get() = if (usesKilograms) 2.5 else 5.0

    fun display(maxLbs: Double): Double =
        if (usesKilograms) WeightConverter.roundToAppropriateIncrement(WeightConverter.lbsToKg(maxLbs), true)
        else WeightConverter.roundToAppropriateIncrement(maxLbs, false)

    fun toStorage(input: Double): Double = if (usesKilograms) WeightConverter.kgToLbs(input) else input

    /** Training maxes handed to the programs, in the lifter's own unit. */
    val trainingMaxes: TrainingMaxes
        get() {
            val u: (Double) -> Double = if (usesKilograms) WeightConverter::lbsToKg else { x -> x }
            return TrainingMaxes(u(squatMax), u(benchMax), u(deadliftMax), u(pressMax), usesKilograms, rounding)
        }
}

class TrainingMaxes(
    val squat: Double, val bench: Double, val deadlift: Double, val press: Double,
    val useKilograms: Boolean, val rounding: WeightRounding,
)

// endregion

// region Lift knowledge

/** Static holds (planks, wall sits) are timed: their sets keep seconds in `reps`. */
object TimedHold {
    private val holds = listOf(
        "plank", "wallsit", "deadhang", "barhang", "activehang", "hollowhold", "hollowbody", "archhold",
        "supermanhold", "bridgehold", "isohold", "hold",
    )
    val defaultRange = 30 to 60

    fun isTimed(name: String): Boolean {
        val key = PersonalBests.key(name)
        return holds.any { key.contains(it) } || key == "lsit" || key.endsWith("lsithold")
    }
}

object Bodyweight {
    private val lifts = listOf("pullup", "chinup", "pushup", "dip", "legraise", "kneeraise", "muscleup", "inverted", "situp")
    const val referencePounds = 150.0

    fun isBodyweight(name: String): Boolean {
        val key = PersonalBests.key(name)
        return lifts.any { key.contains(it) } || key == "dip" || key.endsWith("dip") || TimedHold.isTimed(name)
    }

    /** "BW" or "BW+25". */
    fun label(added: Double?): String = if (added == null || added <= 0) "BW" else "BW+${WeightConverter.format(added)}"

    fun text(weight: Double?, bodyweight: Boolean, empty: String = "—"): String =
        if (bodyweight || weight == 0.0) label(weight) else weight?.let { WeightConverter.format(it) } ?: empty
}

/** Personal bests: the heaviest set for a lift across every cycle, compared by estimated one-rep max. */
object PersonalBests {
    class Best(val estimatedMax: Double, val weight: Double, val reps: Int, val usesKilograms: Boolean, val date: Long?)

    /** Epley's formula. Past 12 reps it overestimates, so those count as 12. */
    fun estimatedMax(weight: Double, reps: Int): Double = if (reps <= 1) weight else weight * (1 + min(reps, 12) / 30.0)

    /** "Pull-ups (BBB)" and "Pull Ups" both become "pullup". */
    fun key(name: String): String {
        val base = split(name).first.lowercase()
        return base.split(Regex("[^\\p{L}\\p{N}]+")).filter { it.isNotEmpty() }.joinToString("") { w ->
            if (w.length > 3 && w.endsWith("s") && !w.endsWith("ss")) w.dropLast(1) else w
        }
    }

    /** "Squat (Lighter)" → ("Squat", " (Lighter)"). */
    fun split(name: String): Pair<String, String> {
        val m = Regex("^(.*?)(\\s*\\([^)]*\\))$").find(name.trim()) ?: return name.trim() to ""
        return m.groupValues[1].trim() to m.groupValues[2]
    }

    private fun pounds(w: Double, kg: Boolean) = if (kg) WeightConverter.kgToLbs(w) else w
    private fun logged(set: ExSet, bodyweight: Boolean): Double? {
        if (bodyweight) return max(set.weight ?: 0.0, 0.0)
        val w = set.weight ?: return null
        return if (w > 0) w else null
    }
    private fun comparable(w: Double, kg: Boolean, bodyweight: Boolean) =
        pounds(w, kg) + if (bodyweight) Bodyweight.referencePounds else 0.0

    fun best(name: String, cycles: List<Cycle>, excluding: Set<Long> = emptySet()): Best? {
        if (TimedHold.isTimed(name)) return null
        val lift = key(name)
        val bodyweight = Bodyweight.isBodyweight(name)
        var best: Best? = null
        for (cycle in cycles) for (day in cycle.days) for (ex in day.exercises) {
            if (key(ex.name) != lift) continue
            for (set in ex.sets) {
                if (set.id in excluding || set.status != SetStatus.Done) continue
                val w = logged(set, bodyweight) ?: continue
                val r = set.reps ?: continue
                if (r <= 0) continue
                val e = estimatedMax(comparable(w, cycle.usesKilograms, bodyweight), r)
                if (e > (best?.estimatedMax ?: 0.0)) best = Best(e, w, r, cycle.usesKilograms, day.completedDate)
            }
        }
        return best
    }

    /** The set that beats [previous], if any. A lift's first session sets the bar rather than counting as a PB. */
    fun newBest(name: String, sets: List<ExSet>, kilograms: Boolean, previous: Best?): ExSet? {
        if (previous == null || TimedHold.isTimed(name)) return null
        val bodyweight = Bodyweight.isBodyweight(name)
        val scored = sets.mapNotNull { s ->
            if (s.status != SetStatus.Done) return@mapNotNull null
            val w = logged(s, bodyweight) ?: return@mapNotNull null
            val r = s.reps ?: return@mapNotNull null
            if (r <= 0) null else s to estimatedMax(comparable(w, kilograms, bodyweight), r)
        }
        val top = scored.maxByOrNull { it.second } ?: return null
        return if (top.second > previous.estimatedMax + 0.01) top.first else null
    }

    /** Every lift with a best, strongest first. */
    fun lifts(cycles: List<Cycle>): List<String> {
        val names = LinkedHashMap<String, String>()
        for (c in cycles) for (d in c.days) for (e in d.exercises) names.putIfAbsent(key(e.name), split(e.name).first)
        return names.values.filter { !TimedHold.isTimed(it) }.sortedBy { it.lowercase() }
    }
}

/** The weight last logged for a lift, so a new set starts there. */
object LastWeight {
    class Session(val weight: Double, val sets: List<ExSet>, val cycle: Cycle)

    fun lastSession(exercise: Exercise, cycles: List<Cycle>, kilograms: Boolean): Session? {
        val key = PersonalBests.key(exercise.name)
        var best: Pair<Long, Session>? = null
        for (cycle in cycles) {
            if (cycle.usesKilograms != kilograms) continue
            for (day in cycle.days) {
                // Days without a date are ordered within their cycle by position.
                val date = day.completedDate ?: (cycle.startDate + day.dayIndex)
                if (best != null && date <= best.first) continue
                for (other in day.exercises) {
                    if (other === exercise || (other.id != 0L && other.id == exercise.id) || PersonalBests.key(other.name) != key) continue
                    val done = other.orderedSets.filter { it.status != SetStatus.NotStarted && it.weight != null }
                    done.lastOrNull()?.weight?.let { best = date to Session(it, other.orderedSets, cycle) }
                }
            }
        }
        return best?.second
    }

    fun find(exercise: Exercise, cycles: List<Cycle>, kilograms: Boolean): Double? = lastSession(exercise, cycles, kilograms)?.weight
}

object PlateCalculator {
    class Result(val plates: List<Double>, val remainder: Double)

    /** Plates per side, heaviest first, using standard plates down to the smallest one owned. */
    fun plates(weight: Double, bar: Double, smallest: Double, kilograms: Boolean): Result? {
        if (weight <= bar) return null
        val standard = if (kilograms) listOf(25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25, 0.5) else listOf(45.0, 35.0, 25.0, 10.0, 5.0, 2.5, 1.25)
        var perSide = (weight - bar) / 2
        val out = ArrayList<Double>()
        for (p in standard.filter { it >= smallest - 0.001 }) {
            while (perSide >= p - 0.001) { out.add(p); perSide -= p }
        }
        return Result(out, if (perSide < 0.01) 0.0 else perSide)
    }

    /** "45 · 25 · 2.5", or "45 ×2 · 10" when a plate repeats. */
    fun describe(plates: List<Double>): String {
        val groups = ArrayList<Pair<Double, Int>>()
        for (p in plates) {
            if (groups.isNotEmpty() && groups.last().first == p) groups[groups.size - 1] = p to groups.last().second + 1 else groups.add(p to 1)
        }
        return groups.joinToString(" · ") { (p, n) -> if (n > 1) "${WeightConverter.format(p)} ×$n" else WeightConverter.format(p) }
    }
}

/** Lighter sets that build up to the working weight: about 40%, 60% and 80% of it, plus the empty bar for barbell lifts. */
object WarmUp {
    data class Step(val weight: Double, val reps: Int)

    fun steps(working: Double, bar: Double, smallest: Double, isBarbell: Boolean): List<Step> {
        val increment = max(smallest * 2, 0.5)
        val floorWeight = if (isBarbell) bar else increment
        if (working < (if (isBarbell) bar * 1.5 else increment * 4)) return emptyList()
        val steps = ArrayList<Step>()
        if (isBarbell) steps.add(Step(bar, 5))
        for ((share, reps) in listOf(0.4 to 5, 0.6 to 3, 0.8 to 2)) {
            val rounded = max(floorWeight, floor(working * share / increment) * increment)
            val previous = steps.lastOrNull()?.weight ?: 0.0
            if (rounded < working && rounded > previous) steps.add(Step(rounded, reps))
        }
        return steps
    }

    fun isBarbell(name: String): Boolean {
        val lower = name.lowercase()
        return listOf("dumbbell", "db ", "cable", "machine", "pulldown", "leg press", "kettlebell", "goblet").none { lower.contains(it) }
    }
}

// endregion

/**
 * Double progression: sets have a rep range (5–8). Once every set reaches the top, the weight goes up next time
 * and the reps start again from the bottom. Programs that work from training maxes (5/3/1) or add weight every
 * session (Greyskull) have their own rules.
 */
object Progression {
    fun usesRepRanges(template: String): Boolean {
        val t = Template.named(template) ?: return true
        return !t.type.usesTrainingMaxes && t.type != ProgramType.GreySkull
    }

    /** The top of the range for a target: 5 → 8, 8 → 12, 12 → 20. */
    fun top(target: Int): Int = if (target < 8) target + 3 else if (target < 12) target + 4 else target + 8

    fun top(set: ExSet): Int = set.repRangeTop ?: top(set.amrapTarget ?: 0)
    fun rangeText(set: ExSet): String = "${set.amrapTarget ?: 0}–${top(set)}"

    enum class Mode { Ranges, Straight }

    fun mode(exercise: Exercise?, template: String): Mode? {
        if (usesRepRanges(template)) return Mode.Ranges
        if (exercise != null && TimedHold.isTimed(exercise.name) && exercise.sets.any { it.isAmrap }) return Mode.Ranges
        if (exercise == null || !exercise.canAlterSets) return null
        return Mode.Straight
    }

    fun earnedIncrease(sets: List<ExSet>, mode: Mode): Boolean = when (mode) {
        Mode.Ranges -> earnedIncrease(sets)
        Mode.Straight -> sets.isNotEmpty() && sets.all {
            it.status == SetStatus.Done && it.weight != null && (it.reps ?: 0) >= (it.amrapTarget ?: 0)
        }
    }

    /** Every ranged set done, each at the top of its range. */
    fun earnedIncrease(sets: List<ExSet>): Boolean {
        val ranged = sets.filter { it.isAmrap && it.amrapTarget != null }
        return ranged.isNotEmpty() && ranged.all { it.status == SetStatus.Done && (it.reps ?: 0) >= top(it) }
    }
}
