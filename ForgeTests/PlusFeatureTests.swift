//
//  PlusFeatureTests.swift
//  ForgeTests
//

import Foundation
import Testing
@testable import Forge

struct ProgressionTests {
    @Test func rangesFromTargets() {
        #expect(Progression.rangeText(forTarget: 5) == "5–8")
        #expect(Progression.rangeText(forTarget: 8) == "8–12")
        #expect(Progression.rangeText(forTarget: 12) == "12–20")
    }

    @Test func goesUpOnlyWhenEverySetHitsTheTop() {
        let top = ExerciseSet(setIndex: 0, weight: 40, reps: 8, isAmrap: true, amrapTargetReps: 5, completionStatus: .completedSuccessfully)
        let alsoTop = ExerciseSet(setIndex: 1, weight: 40, reps: 9, isAmrap: true, amrapTargetReps: 5, completionStatus: .completedSuccessfully)
        let short = ExerciseSet(setIndex: 1, weight: 40, reps: 7, isAmrap: true, amrapTargetReps: 5, completionStatus: .completedSuccessfully)
        #expect(Progression.earnedIncrease([top, alsoTop]))
        #expect(!Progression.earnedIncrease([top, short]))
        #expect(!Progression.earnedIncrease([]))
    }

    @Test func trainingMaxAndLinearProgramsAreLeftAlone() {
        let settings = UserSettings(from: Settings.defaultSettings)
        func cycle(_ type: ProgramType) -> Cycles {
            Template.loadTemplates().first { $0.programType == type }!.createCycle(with: settings)
        }
        #expect(!Progression.usesRepRanges(cycle(.fiveThreeOneBasicProgram)))
        #expect(!Progression.usesRepRanges(cycle(.nSuns4Days)))
        #expect(!Progression.usesRepRanges(cycle(.greySkull)))
        #expect(Progression.usesRepRanges(cycle(.dumbbellUpperLower)))
        #expect(Progression.usesRepRanges(cycle(.hybridUpperLower)))
    }
}

struct WarmUpTests {
    @Test func barbellRampsFromTheBar() {
        let steps = WarmUp.steps(to: 225, bar: 45, smallest: 2.5, isBarbell: true)
        #expect(steps.first == .init(weight: 45, reps: 5))
        #expect(steps.map(\.weight) == [45, 90, 135, 180])
        #expect(steps.allSatisfy { $0.weight < 225 })
    }

    @Test func lightOrDumbbellWork() {
        #expect(WarmUp.steps(to: 55, bar: 45, smallest: 2.5, isBarbell: true).isEmpty)
        let dumbbell = WarmUp.steps(to: 50, bar: 45, smallest: 2.5, isBarbell: false)
        #expect(dumbbell.first?.weight == 20)
        #expect(!WarmUp.isBarbell("Dumbbell Bench Press"))
        #expect(WarmUp.isBarbell("Bench Press"))
    }
}

struct ExportAndLogTests {
    @Test func csvQuotesAndLists() {
        let set = ExerciseSet(setIndex: 0, weight: 135, reps: 5, completionStatus: .completedSuccessfully)
        let skipped = ExerciseSet(setIndex: 1, weight: 135, reps: 5)
        let day = TrainingDay(dayIndex: 0, dayName: "Mon, Upper", day: [Exercise(exerciseIndex: 0, name: "Bench Press", sets: [set, skipped])])
        let cycle = Cycles(startDate: Date(timeIntervalSince1970: 1_790_000_000), template: "Test", usesKilograms: false, trainingDays: [day])
        let lines = WorkoutExport.csv([cycle]).split(separator: "\n")
        #expect(lines.first.map(String.init) == WorkoutExport.header)
        #expect(lines.count == 2)   // the set not done is left out
        #expect(lines[1].contains("\"Day 1 · Mon, Upper\",Bench Press,1,135,lbs,5,Done"))
    }

    @Test func notesFollowTheLift() {
        ExerciseNotes.setNote("Seat at 4", for: "Lat Pulldowns")
        #expect(ExerciseNotes.note(for: "Lat Pulldown") == "Seat at 4")
        ExerciseNotes.setNote("  ", for: "Lat Pulldown")
        #expect(ExerciseNotes.note(for: "Lat Pulldown") == nil)
    }
}

struct TrainingMaxSuggestionTests {
    let settings = UserSettings(from: Settings.defaultSettings)
    func cycle(_ type: ProgramType) -> Cycles {
        Template.loadTemplates().first { $0.programType == type }!.createCycle(with: settings)
    }
    /// Logs every + set of a lift with the given reps.
    func log(_ cycle: Cycles, lift: String, reps: Int) {
        for exercise in cycle.trainingDays.flatMap(\.day)
            where !exercise.canAlterSets && PersonalBests.key(exercise.name) == lift {
            for set in exercise.sets where set.isAmrap {
                set.reps = reps
                set.completionStatus = .completedSuccessfully
            }
        }
    }

    @Test func fiveThreeOneHoldsWhenRepsAreMissed() {
        let c = cycle(.fiveThreeOneBasicProgram)
        log(c, lift: "squat", reps: 8)
        log(c, lift: "benchpress", reps: 0)
        let squat = TrainingMaxSuggestion.suggest(for: .squat, cycle: c, program: .fiveThreeOneBasicProgram, step: 5)
        let bench = TrainingMaxSuggestion.suggest(for: .bench, cycle: c, program: .fiveThreeOneBasicProgram, step: 5)
        #expect(squat.increase == 10)
        #expect(bench.increase == 0)
    }

    @Test func nSunsScalesWithReps() {
        let c = cycle(.nSuns4Days)
        log(c, lift: "squat", reps: 7)
        log(c, lift: "benchpress", reps: 3)
        log(c, lift: "deadlift", reps: 1)
        #expect(TrainingMaxSuggestion.suggest(for: .squat, cycle: c, program: .nSuns4Days, step: 5).increase == 15)
        #expect(TrainingMaxSuggestion.suggest(for: .bench, cycle: c, program: .nSuns4Days, step: 5).increase == 5)
        #expect(TrainingMaxSuggestion.suggest(for: .deadlift, cycle: c, program: .nSuns4Days, step: 5).increase == 0)
    }

    @Test func standardIncreaseWithoutLogs() {
        let c = cycle(.fiveThreeOneBasicProgram)
        #expect(TrainingMaxSuggestion.suggest(for: .press, cycle: c, program: .fiveThreeOneBasicProgram, step: 5).increase == 5)
        #expect(TrainingMaxSuggestion.suggest(for: .deadlift, cycle: nil, program: .nSuns4Days, step: 5).increase == 10)
    }

    @Test func accessoriesProgressButMainLiftsDont() {
        let c = cycle(.fiveThreeOneBasicProgram)
        let all = c.trainingDays.flatMap(\.day)
        let main = all.first { !$0.canAlterSets }
        let accessory = all.first { $0.canAlterSets }
        #expect(Progression.mode(for: main, in: c) == nil)
        #expect(Progression.mode(for: accessory, in: c) == .straight)
        let done = ExerciseSet(setIndex: 0, weight: 50, reps: 10, completionStatus: .completedSuccessfully)
        let noWeight = ExerciseSet(setIndex: 1, weight: nil, reps: 10, completionStatus: .completedSuccessfully)
        let failed = ExerciseSet(setIndex: 1, weight: 50, reps: 6, completionStatus: .failed)
        #expect(Progression.earnedIncrease([done, done], mode: .straight))
        #expect(!Progression.earnedIncrease([done, noWeight], mode: .straight))
        #expect(!Progression.earnedIncrease([done, failed], mode: .straight))
    }
}

struct MovementRepsTests {
    @Test func movementsGetTheirOwnRange() {
        #expect(MovementReps.kind(of: "Squat") == .heavy)
        #expect(MovementReps.kind(of: "Barbell Bench Press") == .heavy)
        #expect(MovementReps.kind(of: "Dumbbell Split Squat") == .compound)
        #expect(MovementReps.kind(of: "Bulgarian Split Squat") == .compound)
        #expect(MovementReps.kind(of: "Romanian Deadlift") == .compound)
        #expect(MovementReps.kind(of: "Pull-up") == .heavy)
        #expect(MovementReps.usualRange(for: "Dumbbell Bench Press")! == (8, 12))
        #expect(MovementReps.usualRange(for: "Bulgarian Split Squat")! == (8, 12))
        #expect(MovementReps.range(for: "Back Squat")! == (5, 8))
        #expect(MovementReps.kind(of: "Dumbbell Lateral Raise") == .isolation)
        #expect(MovementReps.kind(of: "Leg Curl") == .isolation)
        #expect(MovementReps.kind(of: "Squat (BBB)") == .heavy)
        #expect(MovementReps.kind(of: "Juggling") == nil)
    }

    @Test func swappingInARangeProgramRetargetsUndoneSets() {
        let done = ExerciseSet(setIndex: 0, weight: 50, reps: 6, isAmrap: true, amrapTargetReps: 5, completionStatus: .completedSuccessfully)
        let todo = ExerciseSet(setIndex: 1, reps: 5, isAmrap: true, amrapTargetReps: 5)
        let day = TrainingDay(dayIndex: 0, dayName: "Lower", day: [Exercise(exerciseIndex: 0, name: "Squat", sets: [done, todo])])
        ExerciseSwaps.apply(["Squat": "Dumbbell Split Squat"], to: [day], retarget: true)
        #expect(day.day[0].name == "Dumbbell Split Squat")
        #expect(todo.amrapTargetReps == 8 && todo.reps == 8 && Progression.top(of: todo) == 12)
        #expect(done.amrapTargetReps == 5)   // finished sets keep what was done
    }

    @Test func swappingBackRestoresTheProgramsNumbers() {
        let settings = UserSettings(from: Settings.defaultSettings)
        let template = Template.loadTemplates().first { $0.programType == .dumbbellUpperLower }!
        let program = template.programType.createProgram(with: settings).generateDays(with: settings)
        MovementReps.applyTops(to: program)
        let cycle = template.createCycle(with: settings)
        let bss = cycle.trainingDays.flatMap(\.day).first { $0.name == "Bulgarian Split Squat" }!.sets.first!
        #expect(Progression.rangeText(of: bss) == "8–15")
        let lower = cycle.trainingDays.filter { $0.day.contains { $0.name == "Bulgarian Split Squat" } }
        #expect(lower[0].day.first { $0.name == "Bulgarian Split Squat" }?.sets.first?.amrapTargetReps == 8)
        ExerciseSwaps.apply(["Bulgarian Split Squat": "Back Squat"], to: lower, retarget: true, program: program)
        let squat = lower[0].day.first { $0.name == "Back Squat" }!
        #expect(squat.sets.first?.amrapTargetReps == 5)
        ExerciseSwaps.apply(["Back Squat": "Bulgarian Split Squat"], to: lower, retarget: true, program: program)
        #expect(lower[0].day.first { $0.name == "Bulgarian Split Squat" }?.sets.first?.amrapTargetReps == 8)
    }

    @Test func trainingMaxProgramsKeepTheirSets() {
        let settings = UserSettings(from: Settings.defaultSettings)
        let template = Template.loadTemplates().first { $0.programType == .fiveThreeOneBasicProgram }!
        let plain = template.createCycle(with: settings)
        let first = plain.trainingDays.sorted { $0.dayIndex < $1.dayIndex }.first { $0.day.contains { $0.name == "Pull Ups" } }!
        let p = ExerciseSwaps.positions(in: plain.trainingDays)[first.dayIndex]!
        let swapped = template.createCycle(with: settings, swaps: [ExerciseSwaps.Slot(day: p, lift: "Pull Ups"): "Dumbbell Curls"])
        let reps = { (c: Cycles, n: String) in c.trainingDays.sorted { $0.dayIndex < $1.dayIndex }.flatMap(\.day).first { $0.name == n }?.sets.map(\.reps) }
        #expect(reps(swapped, "Dumbbell Curls") == reps(plain, "Pull Ups"))
    }
}

struct ExerciseRangeTests {
    @Test func swappingAStraightMainLiftGivesTheNewLiftsRange() {
        // Upper/Lower + Arms writes squats as a straight 3×5; split squats aren't done like that.
        let program = UpperLowerArmsProgram().trainingDays
        let days = UpperLowerArmsProgram().trainingDays
        let lower = days.filter { $0.day.contains { $0.name == "Squat" } }
        ExerciseSwaps.apply(["Squat": "Bulgarian Split Squat"], to: lower, retarget: true, program: program)
        let split = lower[0].day.first { $0.name == "Bulgarian Split Squat" }!
        #expect(split.sets.allSatisfy { $0.isAmrap && $0.amrapTargetReps == 8 && Progression.top(of: $0) == 12 })
        // Swapping back restores the program's 3×5.
        ExerciseSwaps.apply(["Bulgarian Split Squat": "Squat"], to: lower, retarget: true, program: program)
        let squat = lower[0].day.first { $0.name == "Squat" }!
        #expect(squat.sets.allSatisfy { !$0.isAmrap && $0.reps == 5 && $0.amrapTargetReps == nil })
    }

    @Test func aRangeYouSetIsRememberedForTheExercise() {
        let name = "Test Cable Lunge \(UUID().uuidString.prefix(6))"
        #expect(MovementReps.range(for: name)! == (8, 12))
        MovementReps.save(10, 15, for: name)
        #expect(MovementReps.range(for: name)! == (10, 15))
        #expect(MovementReps.usualRange(for: name)! == (8, 12))
        // Its lighter variant keeps its own.
        #expect(MovementReps.range(for: name + " (Lighter)")! == (8, 12))
        // A new cycle's sets take it.
        let day = TrainingDay(dayIndex: 0, dayName: "Lower", day: [
            Exercise(exerciseIndex: 0, name: name, sets: SizeAndStrength.lift(name, 3, 8, 12).sets)])
        MovementReps.applySaved(to: [day])
        #expect(day.day[0].sets.allSatisfy { $0.amrapTargetReps == 10 && Progression.top(of: $0) == 15 })
        // Going back to the usual range forgets it.
        MovementReps.save(8, 12, for: name)
        #expect(MovementReps.saved(for: name) == nil)
    }

    @Test func twoSetsToFailureProgramsKeepTheirWiderRange() {
        let bench = DumbbellUpperLowerProgram().trainingDays[0].day.first { $0.name == "Dumbbell Bench Press" }!
        #expect(bench.sets.allSatisfy { Progression.top(of: $0) == 15 })
        let split = DumbbellFullBodyProgram().trainingDays.flatMap(\.day).first { $0.name == "Bulgarian Split Squat" }!
        #expect(split.sets.allSatisfy { Progression.top(of: $0) == 15 })
    }
}

struct CustomRangeTests {
    @Test func aChosenRangeSetsTheTop() {
        let exercise = Exercise(exerciseIndex: 0, name: "Cable Woodchop", sets: SetScheme.straight(3, reps: 10))
        Progression.setRange(6, 10, on: exercise)
        let set = exercise.orderedSets[0]
        #expect(set.isAmrap && set.amrapTargetReps == 6 && set.repRangeTop == 10)
        #expect(Progression.rangeText(of: set) == "6–10")
        for s in exercise.sets { s.reps = 10; s.completionStatus = .completedSuccessfully }
        #expect(Progression.earnedIncrease(exercise.sets))
    }

    @Test func theUsualRangeIsNotStored() {
        let exercise = Exercise(exerciseIndex: 0, name: "Curl", sets: SetScheme.straight(2, reps: 10))
        Progression.setRange(12, 20, on: exercise)
        #expect(exercise.sets.allSatisfy { $0.repRangeTop == nil })
        MovementReps.retarget(exercise, to: "Dumbbell Row")
        #expect(exercise.sets.allSatisfy { $0.amrapTargetReps == 8 && Progression.top(of: $0) == 12 })
    }
}

struct SwapOptionTests {
    @Test func bulgarianSplitSquatIsOfferedForLowerBodyLifts() {
        for lift in ["Dumbbell Reverse Lunge", "Walking Lunges", "Goblet Squat", "Back Squat", "Leg Press"] {
            #expect(ExerciseSwaps.alternatives(for: lift).contains("Bulgarian Split Squat"), "\(lift)")
        }
        #expect(!ExerciseSwaps.alternatives(for: "Bulgarian Split Squat").contains { PersonalBests.key($0) == "bulgariansplitsquat" })
    }
}

struct CanditoTests {
    let settings: UserSettings = {
        let s = Settings.defaultSettings
        s.squatMax = 300; s.benchPressMax = 200; s.deadliftMax = 400
        return UserSettings(from: s)
    }()
    var template: Template { Template.loadTemplates().first { $0.programType == .candito6Week }! }

    @Test func sixWeeksTaperingFromFiveDaysToThree() {
        let days = template.createCycle(with: settings).trainingDays.sorted { $0.dayIndex < $1.dayIndex }
        let perWeek = (1...6).map { w in days.filter { $0.dayName.hasPrefix("Week \(w) ") }.count }
        #expect(perWeek == [5, 5, 4, 4, 3, 4])
        #expect(days.first?.dayName == "Week 1 - Lower 1")
    }

    @Test func weightsArePercentagesOfTheMaxPlusPlateSteps() {
        let days = template.createCycle(with: settings).trainingDays.sorted { $0.dayIndex < $1.dayIndex }
        let squat = { (day: Int) in days[day].day.first { PersonalBests.key($0.name) == "squat" }!.orderedSets }
        #expect(squat(0).map(\.weight) == Array(repeating: 240, count: 4))      // 80% of 300
        #expect(squat(10).allSatisfy { $0.weight == 260 && $0.isAmrap })          // week 3: 85% + 5 lb, 4-6 reps
        let mr10 = days[5].day[0]
        #expect(mr10.name == "Squat (MR10)" && mr10.orderedSets[0].amrapTargetReps == 8)
        #expect(days[5].day[1].orderedSets.allSatisfy { $0.weight == 245 && $0.reps == 3 })   // triples +5 lb
        #expect(days[7].day[1].sets.count == 10)                                   // up to 10 back-off triples
    }

    @Test func weekFiveProjectsTheNextMax() {
        let cycle = template.createCycle(with: settings)
        let test = cycle.trainingDays.first { $0.dayName == "Week 5 - Lower 1" }!.day[0].orderedSets[0]
        #expect(test.weight == 290)   // 97.5% of 300 = 292.5, rounded down to loadable plates
        test.reps = 3
        test.completionStatus = .completedSuccessfully
        let s = TrainingMaxSuggestion.suggest(for: .squat, cycle: cycle, program: .candito6Week, step: 5, current: 300)
        #expect(s.increase == 5)      // 290 × 1.06 = 307.4 → +5
        let press = TrainingMaxSuggestion.suggest(for: .press, cycle: cycle, program: .candito6Week, step: 5, current: 135)
        #expect(press.increase == 0)
    }
}
