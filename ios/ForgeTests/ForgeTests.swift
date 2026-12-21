//
//  ForgeTests.swift
//  ForgeTests
//
//  Created by Matthew Bunce on 2025-05-28.
//

import Testing
@testable import Forge

struct ForgeTests {

    @Test func example() async throws {
        // Write your test here and use APIs like `#expect(...)` to check expected conditions.
    }

}

struct ExerciseSwapTests {
    @Test func swapsRenameThatDayEachWeekAndKeepSuffixes() {
        let settings = UserSettings(from: Settings.defaultSettings)
        let template = Template.loadTemplates().first { $0.programType == .fiveThreeOneBBBProgram }!
        let plain = template.createCycle(with: settings)
        let squatDay = plain.trainingDays.sorted { $0.dayIndex < $1.dayIndex }.first { $0.day.contains { $0.name == "Squat" } }!
        let p = ExerciseSwaps.positions(in: plain.trainingDays)[squatDay.dayIndex]!
        let squatOnly = template.createCycle(with: settings, swaps: [ExerciseSwaps.Slot(day: p, lift: "Squat"): "Front Squat"])
        let only = squatOnly.trainingDays.flatMap(\.day).map(\.name)
        #expect(!only.contains("Squat"))
        #expect(only.contains("Front Squat"))
        #expect(only.contains("Squat (BBB)"))   // the BBB squats are on another day

        let bbbDay = plain.trainingDays.sorted { $0.dayIndex < $1.dayIndex }.first { $0.day.contains { $0.name == "Squat (BBB)" } }!
        let b = ExerciseSwaps.positions(in: plain.trainingDays)[bbbDay.dayIndex]!
        let cycle = template.createCycle(with: settings, swaps: [ExerciseSwaps.Slot(day: p, lift: "Squat"): "Front Squat",
                                                                 ExerciseSwaps.Slot(day: b, lift: "Squat"): "Front Squat"])
        let names = cycle.trainingDays.flatMap(\.day).map(\.name)
        #expect(!names.contains("Squat") && !names.contains("Squat (BBB)"))
        #expect(names.contains("Front Squat (BBB)"))
        #expect(names.contains("Bench Press"))
    }

    @Test func liftsListEachLiftOnce() {
        let settings = UserSettings(from: Settings.defaultSettings)
        let days = ProgramType.greySkull.createProgram(with: settings).generateDays(with: settings)
        let lifts = ExerciseSwaps.lifts(in: days)
        #expect(lifts.first == "Bench Press")
        #expect(Set(lifts).count == lifts.count)
        #expect(ExerciseSwaps.alternatives(for: "Squat").contains("Front Squat"))
    }
}
