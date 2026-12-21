package com.mpbunce.forge.core

/** Default set prescriptions. Weights are left blank (and editable) for the lifter to fill in, except for training-max programs. */
object SetScheme {
    fun straight(count: Int, reps: Int?): List<ExSet> = (0 until count).map { ExSet.make(it, reps = reps) }

    /** [count] sets of [reps], the last taken to as many reps as possible (Greyskull's 2×5, 1×5+). */
    fun lastSetAmrap(count: Int, reps: Int): List<ExSet> = (0 until count).map {
        val amrap = it == count - 1
        ExSet.make(it, reps = reps, amrap = amrap, amrapTarget = if (amrap) reps else null)
    }

    /** [count] sets in a rep range, e.g. 4 × 3–5. */
    fun range(count: Int, low: Int, high: Int): List<ExSet> =
        (0 until count).map { ExSet.make(it, reps = low, amrap = true, amrapTarget = low, top = high) }

    /** Locked sets at percentages of a training max; [amrap] holds the indices taken to as many reps as possible. */
    fun percent(tm: Double, sets: List<Pair<Double, Int>>, amrap: Set<Int> = emptySet()): List<ExSet> =
        sets.mapIndexed { i, (pct, reps) ->
            ExSet.make(i, weight = tm * pct, reps = reps, editable = false, amrap = i in amrap, amrapTarget = if (i in amrap) reps else null)
        }
}

interface Program {
    fun days(maxes: TrainingMaxes): List<TrainingDay>
}

enum class ProgramType(val usesTrainingMaxes: Boolean) {
    PushPullLegs(false), UpperLower(false), FullBody(false), GreySkull(false), FiveThreeOne(true), FiveThreeOneBBB(true),
}

class Template(val id: String, val name: String, val description: String, val duration: String, val type: ProgramType) {
    fun createCycle(maxes: TrainingMaxes, startDate: Long = System.currentTimeMillis()): Cycle {
        val days = Programs.of(type).days(maxes)
        // Programs return exact percentages of the training max; round them to loadable weights.
        days.flatMap { it.exercises }.flatMap { it.sets }.forEach { s -> s.weight = s.weight?.let(maxes.rounding::round) }
        return Cycle().also { c ->
            c.startDate = startDate; c.template = name; c.usesKilograms = maxes.useKilograms; c.days = days.toMutableList()
        }
    }

    companion object {
        val all = listOf(
            Template("531", "5/3/1", "Slow, steady strength on the big four lifts", "4 weeks", ProgramType.FiveThreeOne),
            Template("531bbb", "5/3/1 Big But Boring", "5/3/1 plus five sets of ten, for size", "4 weeks", ProgramType.FiveThreeOneBBB),
            Template("greyskull", "Greyskull LP", "Add weight every session on a few big lifts", "2 weeks", ProgramType.GreySkull),
            Template("ppl", "Push Pull Legs", "A push day, a pull day and a leg day", "3 days", ProgramType.PushPullLegs),
            Template("upper_lower_four", "Upper Lower (4 Day)", "Heavy top sets, then volume; each muscle twice a week", "4 days", ProgramType.UpperLower),
            Template("full_body_three", "Full Body (3 Day)", "Squat, bench and deadlift days, each built to a heavy top set", "3 days", ProgramType.FullBody),
        )

        fun named(name: String): Template? = all.firstOrNull { it.name == name }
    }
}

object Programs {
    fun of(type: ProgramType): Program = when (type) {
        ProgramType.PushPullLegs -> PushPullLegs
        ProgramType.UpperLower -> UpperLower
        ProgramType.FullBody -> FullBody
        ProgramType.GreySkull -> GreySkull
        ProgramType.FiveThreeOne -> FiveThreeOneProgram(bbb = false)
        ProgramType.FiveThreeOneBBB -> FiveThreeOneProgram(bbb = true)
    }
}

private fun straightEx(index: Int, name: String, sets: Int, reps: Int) = Exercise.make(index, name, SetScheme.straight(sets, reps))

private fun day(index: Int, name: String, vararg ex: Pair<String, List<ExSet>>) = TrainingDay().also { d ->
    d.dayIndex = index; d.dayName = name
    d.exercises = ex.mapIndexed { i, (n, s) -> Exercise.make(i, n, s) }.toMutableList()
}

object PushPullLegs : Program {
    override fun days(maxes: TrainingMaxes): List<TrainingDay> {
        fun s(c: Int, r: Int) = SetScheme.straight(c, r)
        return listOf(
            day(0, "Push", "Bench Press" to s(4, 6), "Overhead Press" to s(4, 6), "Incline Dumbbell Press" to s(3, 8),
                "Tricep Pushdowns" to s(3, 12), "Lateral Raises" to s(3, 15), "Front Raises" to s(3, 15)),
            day(1, "Pull", "Deadlift" to s(3, 5), "Pull-ups" to s(3, 8), "Barbell Rows" to s(3, 8),
                "Barbell Curls" to s(3, 12), "Rear Delt Flys" to s(3, 15)),
            day(2, "Legs", "Squat" to s(4, 6), "Romanian Deadlift" to s(3, 8), "Leg Press" to s(3, 10),
                "Leg Curls" to s(3, 12), "Calf Raises" to s(4, 12), "Abs" to s(3, 15)),
        )
    }
}

/** The size-and-strength splits: heavy top sets, working sets, accessories taken through a rep range. */
private object SizeAndStrength {
    fun lift(name: String, count: Int, low: Int, high: Int) = TemplateExercise(name, SetScheme.range(count, low, high), true)

    fun upperBench(i: Int) = TrainingDay.make(i, "Upper · Bench", listOf(
        lift("Bench Press", 4, 3, 5), lift("Pull-ups", 4, 5, 8), lift("Incline Bench Press", 3, 8, 12),
        lift("Chest-Supported Row", 3, 8, 12), lift("Lateral Raises", 3, 12, 15),
        lift("Tricep Extensions", 3, 10, 12), lift("Dumbbell Curls", 3, 10, 12),
    ))

    fun lowerSquat(i: Int) = TrainingDay.make(i, "Lower · Squat", listOf(
        lift("Squat", 4, 3, 5), lift("Romanian Deadlift", 3, 6, 8), lift("Bulgarian Split Squat", 3, 8, 12),
        lift("Leg Curls", 3, 10, 12), lift("Calf Raises", 3, 12, 15),
    ))

    fun upperPress(i: Int) = TrainingDay.make(i, "Upper · Press", listOf(
        lift("Overhead Press", 4, 3, 5), lift("Barbell Rows", 4, 6, 8), lift("Close Grip Bench Press", 3, 6, 8),
        lift("Lat Pulldowns", 3, 8, 12), lift("Dips", 3, 8, 12), lift("Hammer Curls", 3, 12, 15),
        lift("Rear Delt Flys", 3, 10, 12),
    ))

    fun lowerDeadlift(i: Int) = TrainingDay.make(i, "Lower · Deadlift", listOf(
        lift("Deadlift", 4, 3, 5), lift("Front Squat", 3, 6, 8), lift("Leg Press", 3, 10, 12),
        lift("Leg Curls", 3, 6, 8), lift("Leg Extensions", 3, 10, 12), lift("Calf Raises", 3, 15, 20),
    ))

    fun threeDay() = listOf(
        TrainingDay.make(0, "Squat", listOf(
            lift("Squat", 4, 3, 5), lift("Close Grip Bench Press", 4, 6, 8), lift("Pull-ups", 3, 8, 10),
            lift("Romanian Deadlift", 3, 6, 8), lift("Lateral Raises", 3, 12, 15), lift("Dumbbell Curls", 3, 10, 12),
        )),
        TrainingDay.make(1, "Bench", listOf(
            lift("Bench Press", 4, 3, 5), lift("Barbell Rows", 4, 6, 8), lift("Bulgarian Split Squat", 3, 10, 12),
            lift("Dumbbell Shoulder Press", 3, 8, 12), lift("Leg Curls", 3, 10, 12), lift("Calf Raises", 3, 12, 15),
        )),
        TrainingDay.make(2, "Deadlift", listOf(
            lift("Deadlift", 4, 3, 5), lift("Overhead Press", 3, 6, 8), lift("Front Squat", 3, 6, 8),
            lift("Dips", 3, 8, 10), lift("Lat Pulldowns", 3, 8, 12), lift("Rear Delt Flys", 3, 8, 12),
            lift("Hammer Curls", 3, 8, 12),
        )),
    )
}

object UpperLower : Program {
    override fun days(maxes: TrainingMaxes) = listOf(
        SizeAndStrength.upperBench(0), SizeAndStrength.lowerSquat(1), SizeAndStrength.upperPress(2), SizeAndStrength.lowerDeadlift(3),
    )
}

object FullBody : Program {
    override fun days(maxes: TrainingMaxes) = SizeAndStrength.threeDay()
}

/** Greyskull LP over two weeks: upper days alternate A (bench, row) and B (press, pull-up); the lower lift runs squat, deadlift, squat. */
object GreySkull : Program {
    override fun days(maxes: TrainingMaxes): List<TrainingDay> {
        val schedule = listOf(
            "a" to "squat", "b" to "deadlift", "a" to "squat",
            "b" to "squat", "a" to "deadlift", "b" to "squat",
        )
        return schedule.mapIndexed { index, (upper, lower) ->
            val ex = ArrayList<Pair<String, List<ExSet>>>()
            if (upper == "a") {
                ex.add("Bench Press" to SetScheme.lastSetAmrap(3, 5)); ex.add("Barbell Row" to SetScheme.lastSetAmrap(3, 5))
            } else {
                ex.add("Overhead Press" to SetScheme.lastSetAmrap(3, 5)); ex.add("Weighted Pullup" to SetScheme.lastSetAmrap(3, 5))
            }
            if (lower == "squat") ex.add("Squat" to SetScheme.lastSetAmrap(3, 5)) else ex.add("Deadlift" to SetScheme.lastSetAmrap(1, 5))
            if (upper == "a") {
                ex.add("Bicep Curl" to SetScheme.straight(3, 12)); ex.add("Tricep Pushdown" to SetScheme.straight(3, 12))
            } else {
                ex.add("Lateral Raise" to SetScheme.straight(3, 15)); ex.add("Rear Delt" to SetScheme.straight(3, 15))
            }
            if (lower == "deadlift") ex.add("Split Squat" to SetScheme.straight(3, 10))
            ex.add("Abs" to SetScheme.straight(3, 15))
            val title = "Week ${index / 3 + 1} · Day ${index % 3 + 1}: ${ex[0].first}, ${if (lower == "squat") "Squat" else "Deadlift"}"
            TrainingDay().also { d ->
                d.dayIndex = index; d.dayName = title
                d.exercises = ex.mapIndexed { i, (n, s) -> Exercise.make(i, n, s) }.toMutableList()
            }
        }
    }
}

object FiveThreeOne {
    class Week(val percentages: List<Double>, val reps: List<Int>, val isDeload: Boolean) {
        /** The top set is taken to as many reps as possible, except on the deload. */
        fun sets(tm: Double): List<ExSet> =
            SetScheme.percent(tm, percentages.zip(reps), if (isDeload) emptySet() else setOf(2))
    }

    val weeks = listOf(
        Week(listOf(0.65, 0.75, 0.85), listOf(5, 5, 5), false),
        Week(listOf(0.70, 0.80, 0.90), listOf(3, 3, 3), false),
        Week(listOf(0.75, 0.85, 0.95), listOf(5, 3, 1), false),
        Week(listOf(0.40, 0.50, 0.60), listOf(5, 5, 5), true),
    )

    /** Boring But Big: 5 sets of 10 at 50% of the training max. */
    fun bbb(tm: Double): List<ExSet> = SetScheme.percent(tm, List(5) { 0.50 to 10 })
}

class FiveThreeOneProgram(private val bbb: Boolean) : Program {
    override fun days(maxes: TrainingMaxes): List<TrainingDay> {
        fun acc(n: String, c: Int, r: Int) = TemplateExercise.accessory(n, c, r)
        return FiveThreeOne.weeks.flatMapIndexed { week, scheme ->
            val suffix = if (scheme.isDeload) " (Deload)" else ""
            fun name(s: String) = "Week ${week + 1} - $s$suffix"
            fun d(i: Int, n: String, ex: List<TemplateExercise>) = TrainingDay.make(week * 4 + i, n, ex)
            if (!bbb) listOf(
                d(0, name("Overhead Press"), listOf(
                    TemplateExercise.lift("Overhead Press", scheme.sets(maxes.press)),
                    acc("Pull Ups", 3, 8), acc("Barbell Curls", 3, 12), acc("Push Downs", 3, 12),
                    acc("Lateral Raises", 3, 15), acc("Rear Delts", 3, 15))),
                d(1, name("Deadlift"), listOf(
                    TemplateExercise.lift("Deadlift", scheme.sets(maxes.deadlift)),
                    acc("Front Squat", 4, 6), acc("Abs", 3, 15), acc("Calfs", 4, 12))),
                d(2, name("Bench Press"), listOf(
                    TemplateExercise.lift("Bench Press", scheme.sets(maxes.bench)),
                    acc("Dumbbell Row", 3, 8), acc("Barbell Curls", 3, 12), acc("Tricep Extensions", 3, 12),
                    acc("Lateral Raises", 3, 15), acc("Rear Delt Flys", 3, 15))),
                d(3, name("Squat"), listOf(
                    TemplateExercise.lift("Squat", scheme.sets(maxes.squat)),
                    acc("RDL", 3, 8), acc("Calf", 4, 12), acc("Abs", 3, 15))),
            ) else listOf(
                d(0, name("OHP + Bench BBB"), listOf(
                    TemplateExercise.lift("Overhead Press", scheme.sets(maxes.press)),
                    TemplateExercise.lift("Bench Press (BBB)", FiveThreeOne.bbb(maxes.bench)),
                    acc("Chin Ups", 3, 8), acc("Dips", 3, 8), acc("Face Pulls", 3, 15))),
                d(1, name("Deadlift + Squat BBB"), listOf(
                    TemplateExercise.lift("Deadlift", scheme.sets(maxes.deadlift)),
                    TemplateExercise.lift("Squat (BBB)", FiveThreeOne.bbb(maxes.squat)),
                    acc("Hanging Knee Raises", 3, 15), acc("Back Extensions", 3, 12))),
                d(2, name("Bench + OHP BBB"), listOf(
                    TemplateExercise.lift("Bench Press", scheme.sets(maxes.bench)),
                    TemplateExercise.lift("Overhead Press (BBB)", FiveThreeOne.bbb(maxes.press)),
                    acc("Barbell Rows", 3, 8), acc("Tricep Extensions", 3, 12), acc("Barbell Curls", 3, 12),
                    acc("Lateral Raises", 3, 15))),
                d(3, name("Squat + Deadlift BBB"), listOf(
                    TemplateExercise.lift("Squat", scheme.sets(maxes.squat)),
                    TemplateExercise.lift("Deadlift (BBB)", FiveThreeOne.bbb(maxes.deadlift)),
                    acc("Leg Curls", 3, 12), acc("Calf Raises", 4, 12), acc("Abs", 3, 15))),
            )
        }
    }
}
