//
//  GreyskullTests.swift
//  ForgeTests
//

import Testing
@testable import Forge

struct GreyskullTests {
    @Test func lowerLiftRotatesIndependentlyOfUpperDays() {
        let days = GreyskullLPProgram().trainingDays
        #expect(days.count == 6)
        let lower = days.map { day in day.day.contains { $0.name == "Deadlift" } ? "D" : "S" }
        #expect(lower == ["S", "D", "S", "S", "D", "S"])
        let upper = days.map { day in day.day.first?.name ?? "" }
        #expect(upper == ["Bench Press", "Overhead Press", "Bench Press", "Overhead Press", "Bench Press", "Overhead Press"])
        // Each lower lift is paired with both upper days over the two weeks.
        let squatDays = Set(days.filter { $0.day.contains { $0.name == "Squat" } }.compactMap { $0.day.first?.name })
        let deadliftDays = Set(days.filter { $0.day.contains { $0.name == "Deadlift" } }.compactMap { $0.day.first?.name })
        #expect(squatDays.count == 2 && deadliftDays.count == 2)
    }
}

struct HybridUpperLowerTests {
    @Test func liftingDaysOnly() {
        let days = HybridUpperLowerProgram().trainingDays
        let names = days.map { $0.dayName }
        let indexes = days.map { $0.dayIndex }
        let lowerSets = days[0].day.reduce(0) { $0 + $1.sets.count }
        let upperSets = days[1].day.reduce(0) { $0 + $1.sets.count }
        let allToFailure = days.allSatisfy { day in day.day.allSatisfy { ex in ex.sets.allSatisfy { $0.isAmrap } } }
        let fiveEach = days.allSatisfy { $0.day.count == 5 }
        #expect(names == ["Lower", "Upper", "Lower", "Upper"])
        #expect(indexes == [0, 1, 2, 3])
        #expect(lowerSets == 18)  // 4 quad + 4 ham + 4 glute + 3 abs + 3 calves
        #expect(upperSets == 15)  // 4 chest + 4 back + 3 shoulder + 4 arms
        #expect(allToFailure)
        #expect(fiveEach)
        // The same lifts each time, so there are only ten to learn and progress.
        #expect(days[0].day.map(\.name) == days[2].day.map(\.name))
        #expect(days[1].day.map(\.name) == days[3].day.map(\.name))
        #expect(days[0].day[0].sets.first !== days[2].day[0].sets.first)
    }

    @Test func hybridRunsPlan() {
        let sessions = RunPlanTemplate.hybridRuns.makeSessions()
        let count = sessions.count
        let allTimed = sessions.allSatisfy { $0.isTimed }
        let hasTempo = sessions.contains { session in session.segments.contains { $0.kind == .tempo } }
        #expect(count == 24)
        #expect(allTimed)
        #expect(hasTempo)
    }
}

struct DayPagerTests {
    private func days(_ names: [String]) -> [TrainingDay] {
        names.enumerated().map { TrainingDay(dayIndex: $0.offset, dayName: $0.element, day: []) }
    }

    @Test func groupsByWeekOrSevens() {
        let weekly = days(["Week 1 - Bench", "Week 1 - Squat", "Week 2 - Bench", "Week 2 - Squat"])
        let weeklyPages = DayPager.pages(weekly).map(\.count)
        #expect(weeklyPages == [2, 2])
        let flat = days((1...9).map { "Day \($0)" })
        let flatPages = DayPager.pages(flat).map(\.count)
        #expect(flatPages == [7, 2])
    }

    @Test func titlesDropRepeatedPrefixes() {
        let weekly = days(["Week 1 - Bench", "Week 1 - Squat", "Week 2 - Bench"])
        let t1 = DayPager.title(for: weekly[2], in: weekly)
        #expect(t1 == "Week 2 · Day 1 · Bench")
        let hybrid = days(["Mon · Lower A", "Wed · Upper A"])
        let t2 = DayPager.title(for: hybrid[1], in: hybrid)
        #expect(t2 == "Day 2 · Upper A")   // old weekday names show as numbered days
        let ppl = days(["Push", "Pull", "Legs"])
        let t3 = DayPager.title(for: ppl[1], in: ppl)
        #expect(t3 == "Day 2 · Pull")
    }
}

struct UpperLowerTests {
    @Test func mainLiftAlternatesWithHeavyTopSets() {
        let days = UpperLowerProgram().trainingDays
        #expect(days.map { $0.day[0].name } == ["Bench Press", "Squat", "Overhead Press", "Deadlift"])
        // Every main lift: 4 sets of 3–5.
        for day in days {
            let sets = day.day[0].sets
            #expect(sets.count == 4 && sets.allSatisfy { $0.amrapTargetReps == 3 && $0.repRangeTop == 5 })
        }
        #expect(days[0].day.map(\.name).contains("Pull-ups"))
        #expect(days[3].day[1].name == "Front Squat")
    }

    @Test func fiveDayAddsAnInclineDay() {
        let days = FiveDayUpperLowerProgram().trainingDays
        #expect(days.count == 5)
        #expect(days[4].day[0].name == "Incline Bench Press")
        #expect(days[0].day[2].name == "Incline Dumbbell Press")
    }

    @Test func fullBodyPrograms() {
        let three = FullBodyThreeDayProgram().trainingDays
        #expect(three.map { $0.day[0].name } == ["Squat", "Bench Press", "Deadlift"])
        let two = FullBodyTwoDayProgram().trainingDays
        #expect(two.map { $0.day.prefix(2).map(\.name) } == [["Squat", "Bench Press"], ["Deadlift", "Overhead Press"]])
        #expect(two[0].day.last?.sets.count == 2)
        // Ranges set by the program survive the movement defaults (incline 8–12, not 8–15).
        let cycle = Template.loadTemplates().first { $0.programType == .upperLowerFourDay }!
            .createCycle(with: UserSettings(from: Settings.defaultSettings))
        let incline = cycle.trainingDays.flatMap { $0.day }.first { $0.name == "Incline Bench Press" }!
        #expect(incline.sets.allSatisfy { $0.repRangeTop == 12 })
    }

    @Test func monolithIsSixWeeksOfThreeDays() {
        let days = BuildingTheMonolithProgram(squat: 300, bench: 200, deadlift: 400, press: 100, usesKilograms: false).trainingDays
        #expect(days.count == 18)
        // Week 1 Monday: squat 70, 80, then 5x5 at 90% of the training max.
        #expect(days[0].day[0].sets.compactMap(\.weight) == [210, 240, 270, 270, 270, 270, 270])
        // Friday: one set of 20 at 45%, then 10 sets of 5 on the press at 70%.
        let twenty = days[2].day[1]
        #expect(twenty.sets.count == 1 && twenty.sets[0].reps == 20 && twenty.sets[0].weight == 135)
        #expect(days[2].day[2].sets.count == 10 && days[2].day[2].sets[0].weight == 70)
        // Week 2 Friday press drops to 50%.
        #expect(days[5].day[2].sets[0].weight == 50)
        // Training maxes go up after week 3: squat +10.
        #expect(days[9].day[0].sets.first?.weight == 310 * 0.70)
    }
}

struct DayNumberingTests {
    @Test func everyDayIsNumbered() {
        let cycle = Cycles(startDate: .now, template: "t", usesKilograms: false,
                           trainingDays: BuildingTheMonolithProgram(squat: 300, bench: 200, deadlift: 400, press: 100,
                                                                    usesKilograms: false).trainingDays)
        let days = cycle.trainingDays.sorted { $0.dayIndex < $1.dayIndex }
        #expect(days[4].displayName == "Week 2 · Day 2 · Deadlift & Bench")
        let ppl = Cycles(startDate: .now, template: "t", usesKilograms: false, trainingDays: FullBodyThreeDayProgram().trainingDays)
        #expect(ppl.trainingDays.sorted { $0.dayIndex < $1.dayIndex }[1].displayName == "Day 2 · Bench")
    }
}

struct BodyweightTextTests {
    @Test func zeroShowsAsBodyweight() {
        #expect(Bodyweight.text(0, isBodyweight: false) == "BW")
        #expect(Bodyweight.text(0, isBodyweight: true) == "BW")
        #expect(Bodyweight.text(25, isBodyweight: true) == "BW+25")
        #expect(Bodyweight.text(135, isBodyweight: false) == "135")
        #expect(Bodyweight.text(nil, isBodyweight: false) == "—")
    }
}

struct DumbbellUpperLowerTests {
    @Test func sameLiftsEachUpperAndLowerDay() {
        let days = DumbbellUpperLowerProgram().trainingDays
        #expect(days.map(\.dayName) == ["Upper", "Lower", "Upper", "Lower"])
        #expect(days[0].day.map(\.name) == days[2].day.map(\.name))
        #expect(days[1].day.map(\.name) == days[3].day.map(\.name))
        // Two sets, both to failure, on everything.
        #expect(days.allSatisfy { $0.day.allSatisfy { $0.sets.count == 2 && $0.sets.allSatisfy(\.isAmrap) } })
        #expect(days[0].day.first?.sets.first?.amrapTargetReps == 8)   // dumbbell press, 8–15
        #expect(days[0].day.last?.sets.first?.amrapTargetReps == 12)
    }

    @Test func fullBodyIsThreeWorkouts() {
        let days = DumbbellFullBodyProgram().trainingDays
        #expect(days.map(\.dayName) == ["A", "B", "C"])
        #expect(days.map { $0.day.count } == [7, 7, 6])
        #expect(days[1].day.prefix(3).map(\.name) == ["Dips", "Pull-up", "Dumbbell Lateral Raise"])
        #expect(Template.loadTemplates().contains { $0.programType == .dumbbellFullBody })
    }
}
