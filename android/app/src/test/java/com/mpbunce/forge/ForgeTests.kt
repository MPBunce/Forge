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

class DailyWorkTests {
    private fun item(m: DailyWorkMethod, reps: Int, sets: Int = 5) = DailyWorkItem().also { it.method = m; it.reps = reps; it.setCount = sets }

    @Test fun targetsPerMethod() {
        assertEquals(50, item(DailyWorkMethod.TotalReps, 50).dailyTarget)
        assertEquals(55, item(DailyWorkMethod.Ladder, 10).dailyTarget)
        assertEquals(50, item(DailyWorkMethod.Sets, 10, 5).dailyTarget)
    }

    @Test fun prescriptionsRead() {
        assertEquals("50 reps across the day", item(DailyWorkMethod.TotalReps, 50).prescription)
        assertEquals("Ladder 1 to 10 (55 reps)", item(DailyWorkMethod.Ladder, 10).prescription)
        assertEquals("5 × 10", item(DailyWorkMethod.Sets, 10, 5).prescription)
    }

    @Test fun quickAddIsASetOrAChunk() {
        assertEquals(10, item(DailyWorkMethod.TotalReps, 50).quickAddAmount)
        assertEquals(5, item(DailyWorkMethod.TotalReps, 25).quickAddAmount)
        assertEquals(1, item(DailyWorkMethod.TotalReps, 3).quickAddAmount)
        assertEquals(10, item(DailyWorkMethod.Sets, 10).quickAddAmount)
    }

    @Test fun switchingMethodKeepsTheDaysTotal() {
        assertEquals(10, DailyWorkMethod.Sets.repsKeepingTotalOf(DailyWorkMethod.TotalReps, 50, 5))
        assertEquals(10, DailyWorkMethod.Ladder.repsKeepingTotalOf(DailyWorkMethod.TotalReps, 55, 5))
        assertEquals(55, DailyWorkMethod.TotalReps.repsKeepingTotalOf(DailyWorkMethod.Ladder, 10, 5))
        assertEquals(1, DailyWorkMethod.Ladder.repsKeepingTotalOf(DailyWorkMethod.TotalReps, 1, 5))
    }

    @Test fun unknownMethodFallsBackToTotalReps() {
        assertEquals(DailyWorkMethod.TotalReps, DailyWorkMethod.from("nope"))
        assertEquals(DailyWorkMethod.Ladder, DailyWorkMethod.from("Ladder"))
    }
}

class StepTests {
    @Test fun firstReadingStartsTheDayAtZero() {
        val s = StepTracker.update(StepState(), 5000, 100)
        assertEquals(0, s.today)
        assertEquals(120, StepTracker.update(s, 5120, 100).today)
    }

    @Test fun anIdleReadingChangesNothing() {
        val s = StepTracker.update(StepTracker.update(StepState(), 500, 7), 800, 7)
        assertEquals(300, StepTracker.update(s, 800, 7).today)
    }

    @Test fun nextDayCountsStepsSinceTheLastLook() {
        val d1 = StepTracker.update(StepTracker.update(StepState(), 1000, 10), 4000, 10)   // 3000 today
        val d2 = StepTracker.update(d1, 4600, 11)                                          // 600 since last look
        assertEquals(600, d2.today)
        assertEquals(1100, StepTracker.update(d2, 5100, 11).today)
    }

    @Test fun aLongGapStartsFromZero() {
        val d1 = StepTracker.update(StepState(), 1000, 10)
        assertEquals(0, StepTracker.update(d1, 9000, 14).today)
    }

    @Test fun aRebootKeepsWhatWasAlreadyCounted() {
        val before = StepTracker.update(StepTracker.update(StepState(), 10000, 20), 12500, 20)   // 2500
        val after = StepTracker.update(before, 300, 20)                                            // counter restarted
        assertEquals(2800, after.today)
        assertEquals(2900, StepTracker.update(after, 400, 20).today)
    }

    @Test fun historyRoundTripsAndFillsAWeek() {
        val m = mapOf(98L to 4000, 100L to 8000)
        val text = StepHistory.encode(m, 100)
        assertEquals(m, StepHistory.decode(text))
        assertEquals(listOf(0, 0, 0, 0, 4000, 0, 8000), StepHistory.week(m, 100))
        assertTrue(StepHistory.decode("garbage;x:y").isEmpty())
    }

    @Test fun oldDaysAreDroppedFromStorage() {
        val text = StepHistory.encode(mapOf(1L to 5, 100L to 6), 100)
        assertEquals(mapOf(100L to 6), StepHistory.decode(text))
    }
}

class GoalTests {
    private fun cycle(vararg lifts: Triple<String, Double, Int>, kg: Boolean = false, done: Boolean = true): Cycle {
        val c = Cycle().also { it.usesKilograms = kg }
        val d = TrainingDay().also { it.completedDate = if (done) 1_000L else null }
        lifts.forEach { (name, w, r) ->
            val e = Exercise().also { it.name = name }
            e.sets.add(ExSet().also { it.weight = w; it.reps = r; it.status = SetStatus.Done })
            d.exercises.add(e)
        }
        c.days.add(d); return c
    }

    @Test fun programNamesMatchTheirLift() {
        assertTrue(Goals.matches("Bench Press", "Bench")); assertTrue(Goals.matches("Bench Press", "Bench Press (Lighter)"))
        assertTrue(Goals.matches("Overhead Press", "Press")); assertFalse(Goals.matches("Squat", "Front Squat Hold"))
    }

    @Test fun bestSetIsTheHeaviestDoneSetInPounds() {
        val cs = listOf(cycle(Triple("Squat", 100.0, 5), kg = true), cycle(Triple("Squat", 200.0, 3)))
        assertEquals(220.462, Goals.bestSet("Squat", cs)!!.lbs, 0.01)
    }

    @Test fun unfinishedSetsDoNotCount() {
        val c = cycle(Triple("Squat", 300.0, 5)); c.days[0].exercises[0].sets[0].status = SetStatus.Failed
        assertNull(Goals.bestSet("Squat", listOf(c)))
    }

    @Test fun liftGoalsTickWhenReachedAndOnlyOnce() {
        val g = Goal().also { it.text = "225lbs Bench"; it.autoLift = "Bench Press"; it.targetLbs = 225.0 }
        assertTrue(Goals.reached(listOf(g), listOf(cycle(Triple("Bench", 215.0, 3)))).isEmpty())
        assertEquals(1, Goals.reached(listOf(g), listOf(cycle(Triple("Bench", 225.0, 1)))).size)
        g.isCompleted = true
        assertTrue(Goals.reached(listOf(g), listOf(cycle(Triple("Bench", 300.0, 1)))).isEmpty())
    }

    @Test fun totalNeedsAllThreeLifts() {
        val g = Goal().also { it.autoLift = Goals.TOTAL; it.targetLbs = 500.0 }
        assertTrue(Goals.reached(listOf(g), listOf(cycle(Triple("Squat", 600.0, 1)))).isEmpty())
        assertEquals(1, Goals.reached(listOf(g), listOf(cycle(Triple("Squat", 200.0, 1), Triple("Bench", 100.0, 1), Triple("Deadlift", 250.0, 1)))).size)
    }

    @Test fun handGoalsNeverAutoTick() {
        assertTrue(Goals.reached(listOf(Goal().also { it.text = "Sub 6-minute mile" }), listOf(cycle(Triple("Squat", 999.0, 1)))).isEmpty())
    }

    @Test fun defaultsCoverTheStarterGoals() {
        val d = Goals.defaults()
        assertEquals(8, d.size); assertEquals(5, d.count { it.isAutoTracked }); assertEquals((0 until 8).toList(), d.map { it.sortOrder })
    }

    @Test fun chartPointsAreEstimatedMaxPerFinishedWorkout() {
        val p = LiftChart.points("Squat", listOf(cycle(Triple("Squat", 100.0, 5)), cycle(Triple("Squat", 500.0, 5), done = false)), false)
        assertEquals(1, p.size); assertEquals(100 * (1 + 5 / 30.0), p[0].oneRepMax, 0.01)
    }
}

class RunningTests {
    @Test fun timesParseAndFormat() {
        assertEquals(25 * 60 + 30, RaceTime.parse("25:30")); assertEquals(3600 + 5 * 60 + 30, RaceTime.parse("1:05:30")); assertEquals(45 * 60, RaceTime.parse("45"))
        assertNull(RaceTime.parse("25:75")); assertNull(RaceTime.parse("abc")); assertNull(RaceTime.parse("")); assertNull(RaceTime.parse("0"))
        assertEquals("21:30", RaceTime.format(21 * 60 + 30)); assertEquals("1:36:00", RaceTime.format(96 * 60))
    }

    @Test fun paceIsPerKilometre() {
        assertEquals("5:00 /km", RaceTime.pace(25 * 60, 5.0)); assertNull(RaceTime.pace(0, 5.0))
        assertEquals("5:12 /km", RaceTime.pace(26 * 60, 5.0))
    }

    @Test fun segmentsRoundTrip() {
        val segs = listOf(Segment.warmUp, Segment.run(60), Segment.walk(90), Segment.runKm(5.5), Segment.tempo(900))
        assertEquals(segs, Segment.decode(Segment.encode(segs)))
    }

    @Test fun durationsAndDistancesRead() {
        assertEquals("90 sec", Segment.formatDuration(90)); assertEquals("5 min", Segment.formatDuration(300)); assertEquals("2:30 min", Segment.formatDuration(150))
        assertEquals("5 km", Segment.formatKm(5.0)); assertEquals("21.1 km", Segment.formatKm(21.1))
    }

    @Test fun couchTo5KHasNineWeeksOfThree() {
        val s = RunPlanTemplate.couchTo5K.make()
        assertEquals(27, s.size); assertEquals(9, s.maxOf { it.week })
        assertEquals("Run 60 sec / walk 90 sec × 8", s.first().summary)
        assertEquals(30 * 60 + 600, s.last().totalSeconds)
        assertTrue(s.all { it.isTimed })
    }

    @Test fun distancePlansAreInKilometres() {
        val half = RunPlanTemplate.halfMarathon.make()
        assertEquals(36, half.size); assertFalse(half.first().isTimed); assertEquals("Run 4 km", half.first().summary)
        assertEquals(RaceDistance.Half, half.last().raceDistance); assertEquals("Run 21.1 km", half.last().summary)
    }

    @Test fun everyTemplateHasThreeRunsAWeek() {
        RunPlanTemplate.all.forEach { t -> t.make().groupBy { it.week }.values.forEach { assertEquals(t.name, 3, it.size) } }
        assertEquals(RaceDistance.TenK, RunPlanTemplate.fiveToTenK.make().last().raceDistance)
    }

    @Test fun completedSessionCountsLoggedOrPlannedDistance() {
        val s = RunPlanTemplate.halfMarathon.make().first()
        assertEquals(0.0, s.coveredKm, 0.0)
        s.completedDate = 1L; assertEquals(4.0, s.coveredKm, 0.0)
        s.loggedKm = 4.6; assertEquals(4.6, s.coveredKm, 0.0)
    }

    @Test fun raceGoalsTickFromLoggedRaces() {
        fun race(secs: Int, date: Long) = RaceResult().also { it.distance = RaceDistance.FiveK; it.seconds = secs; it.date = date }
        val list = listOf(race(26 * 60, 100), race(20 * 60, 300), race(22 * 60, 200))
        assertEquals(100L, RaceGoals.firstFinish(list)!!.date); assertEquals(20 * 60, RaceGoals.best(list)!!.seconds)
        assertEquals(300L, RaceGoals.targetHit(RaceDistance.FiveK, list)!!.date)
        assertNull(RaceGoals.targetHit(RaceDistance.FiveK, listOf(race(23 * 60, 1)))); assertNull(RaceGoals.firstFinish(emptyList()))
    }
}
