//
//  CarryOverTests.swift
//  ForgeTests
//

import Foundation
import SwiftData
import Testing
@testable import Forge

@MainActor
struct CarryOverTests {
    private let settings = UserSettings(from: Settings.defaultSettings)

    private func template(_ type: ProgramType) -> Template {
        Template.loadTemplates().first { $0.programType == type }!
    }

    @Test func swapsCarryIntoTheNextCycle() {
        let dumbbell = template(.dumbbellUpperLower)
        let slot = ExerciseSwaps.Slot(day: 1, lift: "Bulgarian Split Squat")
        let cycle = dumbbell.createCycle(with: settings, swaps: [slot: "Reverse Lunges"])
        let swaps = ExerciseSwaps.made(in: cycle, template: dumbbell, settings: settings)
        #expect(swaps == [slot: "Reverse Lunges"])

        let next = dumbbell.createCycle(with: settings, swaps: swaps)
        let lower = next.trainingDays.first { $0.dayIndex == 1 }!
        #expect(lower.day.first?.name == "Reverse Lunges")
        // The other lower day isn't linked to it.
        let otherLower = next.trainingDays.first { $0.dayIndex == 3 }!
        #expect(otherLower.day.first?.name == "Bulgarian Split Squat")
    }

    @Test func noSwapsMeansNothingCarries() {
        let greyskull = template(.greySkull)
        let cycle = greyskull.createCycle(with: settings)
        #expect(ExerciseSwaps.made(in: cycle, template: greyskull, settings: settings).isEmpty)
    }

    @Test func aLateSwapStillCarries() {
        let dumbbell = template(.dumbbellUpperLower)
        let cycle = dumbbell.createCycle(with: settings)
        // Swapped mid-cycle: only the last two days changed.
        let later = cycle.trainingDays.filter { $0.dayIndex >= 2 }
        ExerciseSwaps.apply(["Pull-up": "Lat Pulldown"], to: later)
        #expect(ExerciseSwaps.made(in: cycle, template: dumbbell, settings: settings)
                == [ExerciseSwaps.Slot(day: 2, lift: "Pull-up"): "Lat Pulldown"])
    }

    @Test func aSwapOnOneDayLeavesTheSameLiftOnOtherDays() {
        // Upper/Lower + Arms: Lower A's squat and Lower B's front squat are separate lifts.
        let arms = template(.upperLowerArms)
        let cycle = arms.createCycle(with: settings, swaps: [ExerciseSwaps.Slot(day: 1, lift: "Squat"): "Safety Bar Squat"])
        let names = { (i: Int) in cycle.trainingDays.first { $0.dayIndex == i }!.day.map(\.name) }
        #expect(names(1).contains("Safety Bar Squat"))
        #expect(names(3).contains("Front Squat"))
        #expect(ExerciseSwaps.made(in: cycle, template: arms, settings: settings)
                == [ExerciseSwaps.Slot(day: 1, lift: "Squat"): "Safety Bar Squat"])

        // 4-day Upper/Lower: both lower days have leg curls and calf raises.
        let ul = template(.upperLowerFourDay)
        let swapped = ul.createCycle(with: settings, swaps: [ExerciseSwaps.Slot(day: 3, lift: "Leg Curls"): "Nordic Curls"])
        let day = { (i: Int) in swapped.trainingDays.first { $0.dayIndex == i }!.day.map(\.name) }
        #expect(day(1).contains("Leg Curls"))
        #expect(day(3).contains("Nordic Curls") && !day(3).contains("Leg Curls"))
    }

    @Test func armsLowerBRunsDeadliftThenFrontSquat() {
        let arms = template(.upperLowerArms)
        let lowerB = { (cycle: Cycles) in
            cycle.trainingDays.first { $0.dayIndex == 3 }!.day.sorted { $0.exerciseIndex < $1.exerciseIndex }
        }
        let cycle = arms.createCycle(with: settings)
        #expect(lowerB(cycle).prefix(2).map(\.name) == ["Deadlift", "Front Squat"])

        // A cycle started before the change still says "Squat (Lighter)": not a swap.
        lowerB(cycle)[1].name = "Squat (Lighter)"
        #expect(ExerciseSwaps.made(in: cycle, template: arms, settings: settings).isEmpty)

        // But a lifter's own swap of the old lift still carries, without the old tag.
        lowerB(cycle)[1].name = "Safety Bar Squat (Lighter)"
        #expect(ExerciseSwaps.made(in: cycle, template: arms, settings: settings)
                == [ExerciseSwaps.Slot(day: 3, lift: "Front Squat"): "Safety Bar Squat"])
    }

    @Test func fiveDayLowerDaysRunCompoundVariationAccessoriesCalvesAbs() {
        let cycle = template(.upperLowerFiveDay).createCycle(with: settings)
        let names = { (i: Int) in
            cycle.trainingDays.first { $0.dayIndex == i }!.day.sorted { $0.exerciseIndex < $1.exerciseIndex }.map(\.name)
        }
        #expect(names(1) == ["Squat", "Romanian Deadlift", "Bulgarian Split Squat", "Leg Curls",
                             "Calf Raises", "Hanging Leg Raises"])
        #expect(names(3) == ["Deadlift", "Front Squat", "Leg Press", "Leg Curls", "Leg Extensions",
                             "Calf Raises", "Cable Crunches"])
        // The 4-day split keeps its lower days as they were.
        let four = template(.upperLowerFourDay).createCycle(with: settings)
        #expect(four.trainingDays.first { $0.dayIndex == 1 }!.day.last?.name == "Calf Raises")
    }

    @Test func aFiveDayCycleFromBeforeAbsShowsNoSwaps() {
        // A cycle started before the abs slots existed still lines up with the program.
        let five = template(.upperLowerFiveDay)
        let cycle = five.createCycle(with: settings)
        for day in cycle.trainingDays where day.dayIndex == 1 || day.dayIndex == 3 {
            day.day.removeAll { $0.name == "Hanging Leg Raises" || $0.name == "Cable Crunches" }
        }
        #expect(ExerciseSwaps.made(in: cycle, template: five, settings: settings).isEmpty)
    }

    @Test func inWeeklyProgramsASwapFollowsTheSameDayEachWeek() {
        let wendler = template(.fiveThreeOneBasicProgram)
        let fresh = wendler.createCycle(with: settings)
        let positions = ExerciseSwaps.positions(in: fresh.trainingDays)
        let firstWithPullUps = fresh.trainingDays.sorted { $0.dayIndex < $1.dayIndex }
            .first { $0.day.contains { $0.name == "Pull Ups" } }!
        let p = positions[firstWithPullUps.dayIndex]!
        let cycle = wendler.createCycle(with: settings, swaps: [ExerciseSwaps.Slot(day: p, lift: "Pull Ups"): "Chin Ups"])
        for day in cycle.trainingDays {
            let names = day.day.map(\.name)
            if positions[day.dayIndex] == p {
                #expect(!names.contains("Pull Ups"), "\(day.dayName)")
            }
        }
        #expect(cycle.trainingDays.filter { positions[$0.dayIndex] == p }.count > 1)
    }

    @Test func lastUsedPicksTheNewestCycleOfThatProgram() {
        let dumbbell = template(.dumbbellUpperLower)
        let old = dumbbell.createCycle(with: settings, startDate: .now.addingTimeInterval(-90 * 86_400),
                                       swaps: [ExerciseSwaps.Slot(day: 0, lift: "Pull-up"): "Chin-up"])
        let newest = dumbbell.createCycle(with: settings, swaps: [ExerciseSwaps.Slot(day: 0, lift: "Pull-up"): "Lat Pulldown"])
        let other = template(.greySkull).createCycle(with: settings)
        #expect(ExerciseSwaps.lastUsed(for: dumbbell, in: [old, newest, other], settings: settings)
                == [ExerciseSwaps.Slot(day: 0, lift: "Pull-up"): "Lat Pulldown"])
    }

    @Test func newSetsStartFromTheLastWeightUsed() throws {
        let container = try ModelContainer(for: Cycles.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let greyskull = template(.greySkull)

        let older = greyskull.createCycle(with: settings, startDate: .now.addingTimeInterval(-30 * 86_400))
        let newer = greyskull.createCycle(with: settings, startDate: .now.addingTimeInterval(-2 * 86_400))
        context.insert(older)
        context.insert(newer)

        func log(_ cycle: Cycles, day: Int, _ weights: [Double]) {
            let bench = cycle.trainingDays.first { $0.dayIndex == day }!.day.first { $0.name == "Bench Press" }!
            for (set, weight) in zip(bench.orderedSets, weights) {
                set.weight = weight
                set.completionStatus = .completedSuccessfully
            }
        }
        log(older, day: 0, [100, 100, 100])
        log(newer, day: 0, [135, 135, 140])
        try context.save()

        // Bench comes up again on day 2 of the newer cycle.
        let today = newer.trainingDays.first { $0.dayIndex == 2 }!.day.first { $0.name == "Bench Press" }!
        #expect(LastWeight.find(for: today, in: [older, newer], usesKilograms: false) == 140)
        // Different unit: nothing to go on.
        #expect(LastWeight.find(for: today, in: [older, newer], usesKilograms: true) == nil)
    }
}

struct DailyWorkSwitchTests {
    @Test func switchingKeepsTheDaysTotal() {
        // 50 reps across the day → 5 sets of 10.
        #expect(DailyWorkMethod.sets.reps(keepingTotalOf: .totalReps, reps: 50, setCount: 5) == 10)
        // And back again.
        #expect(DailyWorkMethod.totalReps.reps(keepingTotalOf: .sets, reps: 10, setCount: 5) == 50)
        // 55 reps as a ladder is 1 to 10.
        #expect(DailyWorkMethod.ladder.reps(keepingTotalOf: .totalReps, reps: 55, setCount: 5) == 10)
        #expect(DailyWorkMethod.totalReps.reps(keepingTotalOf: .ladder, reps: 10, setCount: 5) == 55)
    }
}

struct BodyweightTests {
    @Test func recognisesBodyweightLifts() {
        for name in ["Pull-up", "Pull-ups", "Chin-ups/Pull-ups", "Dips", "Push-ups", "Hanging Leg Raise", "Weighted Pull-up (Mastery)"] {
            #expect(Bodyweight.isBodyweight(name), "\(name)")
        }
        for name in ["Lat Pulldown", "Bench Press", "Dumbbell Fly", "One-Arm Dumbbell Row"] {
            #expect(!Bodyweight.isBodyweight(name), "\(name)")
        }
    }

    @Test func labelsAddedWeight() {
        #expect(Bodyweight.label(added: nil) == "BW")
        #expect(Bodyweight.label(added: 0) == "BW")
        #expect(Bodyweight.label(added: 25) == "BW+25")
    }

    @MainActor @Test func moreRepsAtBodyweightIsAPB() throws {
        let container = try ModelContainer(for: Cycles.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let old = ExerciseSet(setIndex: 0, weight: 0, reps: 6, completionStatus: .completedSuccessfully)
        let new = ExerciseSet(setIndex: 0, weight: 0, reps: 8, completionStatus: .completedSuccessfully)
        let day = TrainingDay(dayIndex: 0, dayName: "Upper", day: [Exercise(exerciseIndex: 0, name: "Pull-up", sets: [old])])
        let today = Exercise(exerciseIndex: 1, name: "Pull-up", sets: [new])
        let cycle = Cycles(startDate: .now, template: "Test", usesKilograms: false, trainingDays: [day])
        context.insert(cycle)
        context.insert(today)
        try context.save()
        let previous = try #require(PersonalBests.best(for: "Pull-up", in: [cycle]))
        #expect(previous.reps == 6)
        #expect(PersonalBests.newBest(among: [new], usesKilograms: false, previous: previous) === new)
    }
}
