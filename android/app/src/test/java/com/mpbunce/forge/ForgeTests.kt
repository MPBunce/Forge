package com.mpbunce.forge

import com.mpbunce.forge.core.*
import org.junit.Assert.*
import org.junit.Test

class WeightTests {
    @Test fun formatDropsTrailingZeros() {
        assertEquals("65", WeightConverter.format(65.0)); assertEquals("67.5", WeightConverter.format(67.5))
        assertEquals("1.25", WeightConverter.format(1.25)); assertEquals("142.5", WeightConverter.format(142.5))
        assertEquals("1000", WeightConverter.format(1000.0))
    }

    @Test fun roundingKeepsWeightsLoadable() {
        val lbs = WeightRounding(2.5, 45.0)
        assertEquals(130.0, lbs.round(130.0), 0.0); assertEquals(130.0, lbs.round(133.0), 0.0)
        assertEquals(45.0, lbs.round(20.0), 0.0) // never under the bar
        val micro = WeightRounding(1.25, 45.0)
        assertEquals(132.5, micro.round(133.0), 0.0)
        val kg = WeightRounding(1.25, 20.0)
        assertEquals(62.5, kg.round(63.9), 0.0)
    }

    @Test fun convertsBetweenUnits() {
        assertEquals(100.0, WeightConverter.kgToLbs(WeightConverter.lbsToKg(100.0)), 0.001)
        assertEquals(225.0, WeightConverter.roundToAppropriateIncrement(227.0, false), 0.0)
        assertEquals(60.0, WeightConverter.roundToAppropriateIncrement(60.9, true), 0.0)
    }
}

class ProgramTests {
    private val maxes = Settings(squatMax = 200.0, benchMax = 150.0, deadliftMax = 250.0, pressMax = 100.0).trainingMaxes
    private fun template(type: ProgramType) = Template.all.first { it.type == type }

    @Test fun fiveThreeOneWeeklyPercentagesAreRounded() {
        val cycle = template(ProgramType.FiveThreeOne).createCycle(maxes)
        assertEquals(16, cycle.days.size)
        val squat = cycle.sortedDays[3].exercises.first { it.name == "Squat" }.orderedSets
        assertEquals(listOf(130.0, 150.0, 170.0), squat.map { it.weight }) // 65/75/85% of 200
        assertEquals(listOf(5, 5, 5), squat.map { it.reps })
        assertTrue(squat[2].isAmrap && !squat[0].isAmrap && !squat[0].isEditable)
        val week3 = cycle.sortedDays[11].exercises.first { it.name == "Squat" }.orderedSets
        assertEquals(listOf(5, 3, 1), week3.map { it.reps })
        assertEquals(listOf(150.0, 170.0, 190.0), week3.map { it.weight })
        // Deload week has no AMRAP.
        assertTrue(cycle.sortedDays[15].exercises.first { it.name == "Squat" }.sets.none { it.isAmrap })
    }

    @Test fun bbbAddsFiveSetsOfTen() {
        val cycle = template(ProgramType.FiveThreeOneBBB).createCycle(maxes)
        val bbb = cycle.sortedDays[0].exercises.first { it.name == "Bench Press (BBB)" }
        assertEquals(5, bbb.sets.size); assertTrue(bbb.sets.all { it.reps == 10 && it.weight == 75.0 })
    }

    @Test fun greyskullRunsTwoWeeks() {
        val cycle = template(ProgramType.GreySkull).createCycle(maxes)
        assertEquals(6, cycle.days.size)
        val d0 = cycle.sortedDays[0]
        assertEquals(listOf("Bench Press", "Barbell Row", "Squat"), d0.exercises.take(3).map { it.name })
        assertTrue(d0.exercises[0].orderedSets.last().isAmrap)
        assertEquals(1, cycle.sortedDays[1].exercises.first { it.name == "Deadlift" }.sets.size)
        assertTrue(cycle.sortedDays[1].exercises.any { it.name == "Split Squat" })
    }

    @Test fun upperLowerUsesRepRangesAndNextDayWalksTheCycle() {
        val cycle = template(ProgramType.UpperLower).createCycle(maxes)
        val bench = cycle.sortedDays[0].exercises[0]
        assertEquals("3–5", Progression.rangeText(bench.sets[0]))
        assertEquals(cycle.sortedDays[0], cycle.nextDay)
        cycle.sortedDays[0].completedDate = 1
        assertEquals(cycle.sortedDays[1], cycle.nextDay); assertFalse(cycle.isCompleted)
        cycle.days.forEach { it.completedDate = 1 }
        assertTrue(cycle.isCompleted); assertNull(cycle.nextDay)
    }

    @Test fun everyProgramBuildsAndEveryCalculatedWeightIsLoadable() {
        val kg = Settings(usesKilograms = true).trainingMaxes
        for (t in Template.all) {
            val cycle = t.createCycle(kg)
            assertTrue(t.name, cycle.usesKilograms && cycle.days.isNotEmpty())
            cycle.days.flatMap { it.exercises }.flatMap { it.sets }.mapNotNull { it.weight }.forEach { w ->
                assertTrue("$w in ${t.name}", w >= 20.0 && Math.abs(w / 2.5 - Math.rint(w / 2.5)) < 1e-6)
            }
        }
    }

    @Test fun displayNamesAreNumbered() {
        val d = TrainingDay().also { it.dayIndex = 1; it.dayName = "Pull" }
        assertEquals("Day 2 · Pull", d.displayName)
        d.dayName = "Week 2 - Squat"; assertEquals("Week 2 - Squat", d.displayName)
    }
}

class ProgressionTests {
    private fun rangeSets(vararg reps: Int, status: SetStatus = SetStatus.Done) =
        reps.mapIndexed { i, r -> ExSet.make(i, weight = 100.0, reps = r, amrap = true, amrapTarget = 5, status = status) }

    @Test fun topOfRange() {
        assertEquals(8, Progression.top(5)); assertEquals(12, Progression.top(8)); assertEquals(20, Progression.top(12))
    }

    @Test fun weightGoesUpOnlyWhenEverySetHitsTheTop() {
        assertTrue(Progression.earnedIncrease(rangeSets(8, 8, 8)))
        assertFalse(Progression.earnedIncrease(rangeSets(8, 8, 7)))
        assertFalse(Progression.earnedIncrease(rangeSets(8, 8, 8, status = SetStatus.Failed)))
        assertFalse(Progression.earnedIncrease(rangeSets(8, 8, 8, status = SetStatus.NotStarted)))
    }

    @Test fun ownTopWins() {
        val s = ExSet.make(0, reps = 6, amrap = true, amrapTarget = 6, top = 10)
        assertEquals(10, Progression.top(s)); assertEquals("6–10", Progression.rangeText(s))
    }

    @Test fun modesFollowTheProgram() {
        assertEquals(Progression.Mode.Ranges, Progression.mode(null, "Upper Lower (4 Day)"))
        assertNull(Progression.mode(Exercise.make(0, "Squat", emptyList(), canAlterSets = false), "5/3/1"))
        assertEquals(Progression.Mode.Straight, Progression.mode(Exercise.make(0, "Curls", emptyList()), "5/3/1"))
        val straight = listOf(ExSet.make(0, weight = 50.0, reps = 12, amrapTarget = 12, status = SetStatus.Done))
        assertTrue(Progression.earnedIncrease(straight, Progression.Mode.Straight))
    }
}

class LiftTests {
    private fun cycle(vararg sessions: Triple<String, Long, List<Pair<Double, Int>>>, kg: Boolean = false): Cycle {
        val c = Cycle().also { it.startDate = 0; it.usesKilograms = kg }
        sessions.forEachIndexed { i, (name, date, sets) ->
            val ex = Exercise.make(0, name, sets.mapIndexed { j, (w, r) -> ExSet.make(j, weight = w, reps = r, status = SetStatus.Done) })
            ex.id = (i + 1).toLong()
            c.days.add(TrainingDay().also { it.dayIndex = i; it.completedDate = date; it.exercises = mutableListOf(ex) })
        }
        return c
    }

    @Test fun estimatedMaxCompares225x5With235x1() {
        assertTrue(PersonalBests.estimatedMax(225.0, 5) > PersonalBests.estimatedMax(235.0, 1))
        assertEquals(PersonalBests.estimatedMax(100.0, 12), PersonalBests.estimatedMax(100.0, 20), 0.0)
    }

    @Test fun namesMatchLoosely() {
        assertEquals(PersonalBests.key("Pull Ups"), PersonalBests.key("Pull-ups (BBB)")); assertEquals("benchpress", PersonalBests.key("Bench Press"))
        assertEquals(PersonalBests.key("Barbell Rows"), PersonalBests.key("Barbell Row"))
    }

    @Test fun bestAndNewBest() {
        val c = cycle(Triple("Bench Press", 10L, listOf(135.0 to 5, 145.0 to 3)))
        val best = PersonalBests.best("bench press", listOf(c))!!
        assertEquals(145.0 * (1 + 3 / 30.0), best.estimatedMax, 0.001); assertEquals(3, best.reps)
        val heavier = ExSet.make(0, weight = 155.0, reps = 5, status = SetStatus.Done)
        assertSame(heavier, PersonalBests.newBest("Bench Press", listOf(heavier), false, best))
        assertNull(PersonalBests.newBest("Bench Press", listOf(ExSet.make(0, weight = 135.0, reps = 5, status = SetStatus.Done)), false, best))
        assertNull(PersonalBests.newBest("Bench Press", listOf(heavier), false, null)) // first session sets the bar
        assertNull(PersonalBests.best("Squat", listOf(c)))
    }

    @Test fun moreRepsAtBodyweightIsAPB() {
        val c = cycle(Triple("Pull-up", 10L, listOf(0.0 to 6)))
        val prev = PersonalBests.best("Pull-up", listOf(c))!!
        assertEquals(6, prev.reps)
        val more = ExSet.make(0, weight = 0.0, reps = 8, status = SetStatus.Done)
        assertSame(more, PersonalBests.newBest("Pull-up", listOf(more), false, prev))
    }

    @Test fun recognisesBodyweightLiftsAndLabels() {
        for (n in listOf("Pull-up", "Pull-ups", "Chin-ups/Pull-ups", "Dips", "Push-ups", "Hanging Leg Raise")) assertTrue(n, Bodyweight.isBodyweight(n))
        for (n in listOf("Lat Pulldown", "Bench Press", "Dumbbell Fly")) assertFalse(n, Bodyweight.isBodyweight(n))
        assertEquals("BW", Bodyweight.label(null)); assertEquals("BW+25", Bodyweight.label(25.0))
        assertTrue(TimedHold.isTimed("Plank")); assertFalse(TimedHold.isTimed("Barbell Sit-up"))
    }

    @Test fun lastWeightIsTheNewestDoneSessionInTheSameUnit() {
        val older = cycle(Triple("Bench Press", 10L, listOf(100.0 to 5)))
        val newer = cycle(Triple("Bench Press", 20L, listOf(135.0 to 5, 140.0 to 5)))
        val today = Exercise.make(0, "Bench Press", SetScheme.straight(3, 5)).also { it.id = 99 }
        assertEquals(140.0, LastWeight.find(today, listOf(older, newer), false)!!, 0.0)
        assertNull(LastWeight.find(today, listOf(older, newer), true))
        // Programmed weights that weren't done don't count.
        val planned = Cycle().also { c -> c.days.add(TrainingDay().also { d -> d.completedDate = 30; d.exercises.add(Exercise.make(0, "Bench Press", listOf(ExSet.make(0, weight = 300.0, reps = 5)))) }) }
        assertEquals(140.0, LastWeight.find(today, listOf(older, newer, planned), false)!!, 0.0)
    }

    @Test fun plates() {
        val r = PlateCalculator.plates(225.0, 45.0, 2.5, false)!!
        assertEquals(listOf(45.0, 45.0), r.plates); assertEquals(0.0, r.remainder, 0.0)
        assertEquals("45 ×2", PlateCalculator.describe(r.plates))
        assertEquals("45 · 25 · 2.5", PlateCalculator.describe(PlateCalculator.plates(45 + 2 * 72.5, 45.0, 2.5, false)!!.plates))
        assertNull(PlateCalculator.plates(45.0, 45.0, 2.5, false))
        assertEquals(0.5, PlateCalculator.plates(46.0, 20.0, 1.25, true)!!.remainder + 0.0, 13.0) // can't make it exactly
    }

    @Test fun warmUpsRampToTheWorkingWeight() {
        val steps = WarmUp.steps(200.0, 45.0, 2.5, true)
        assertEquals(45.0, steps.first().weight, 0.0)
        assertTrue(steps.zipWithNext().all { (a, b) -> b.weight > a.weight } && steps.last().weight < 200.0)
        assertTrue(WarmUp.steps(50.0, 45.0, 2.5, true).isEmpty())
        assertFalse(WarmUp.isBarbell("Dumbbell Curl")); assertTrue(WarmUp.isBarbell("Squat"))
    }

    @Test fun setStatusCycles() {
        val s = ExSet.make(0)
        s.cycleStatus(); assertEquals(SetStatus.Done, s.status)
        s.cycleStatus(); assertEquals(SetStatus.Failed, s.status)
        s.cycleStatus(); assertEquals(SetStatus.NotStarted, s.status)
    }
}
