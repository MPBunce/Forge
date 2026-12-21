//
//  ReorderTests.swift
//  ForgeTests
//

import Testing
import SwiftData
@testable import Forge

@MainActor
struct ReorderTests {
    let container: ModelContainer
    let context: ModelContext

    init() throws {
        container = try ModelContainer(for: Cycles.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        context = container.mainContext
    }

    private func day(_ index: Int, _ names: [String]) -> TrainingDay {
        TrainingDay(dayIndex: index, dayName: "Day", day: names.enumerated().map { i, name in
            Exercise(exerciseIndex: i, name: name, sets: SetScheme.straight(3, reps: 5))
        })
    }

    @Test func reorderingKeepsProgramSlotsAndCarriesToLaterWeeks() throws {
        let settings = UserSettings(from: Settings.defaultSettings)
        let cycle = Template.loadTemplates().first { $0.programType == .upperLowerArms }!.createCycle(with: settings)
        context.insert(cycle)
        let week1 = day(0, ["Squat", "Leg Curls", "Plank"])
        let week2 = day(5, ["Squat", "Leg Curls", "Plank"])
        let other = day(6, ["Bench Press", "Plank", "Squat"])
        cycle.trainingDays = [week1, week2, other]

        var order = week1.orderedExercises
        order.move(fromOffsets: [2], toOffset: 0)   // Plank first
        week1.reorder(order, in: cycle)

        #expect(week1.orderedExercises.map(\.name) == ["Plank", "Squat", "Leg Curls"])
        #expect(week2.orderedExercises.map(\.name) == ["Plank", "Squat", "Leg Curls"])
        #expect(other.orderedExercises.map(\.name) == ["Bench Press", "Plank", "Squat"])   // different day, untouched
        // The program's slots don't move, so swaps still line up with the program.
        #expect(week1.day.first { $0.name == "Plank" }?.exerciseIndex == 2)
    }

    @Test func aNewCycleStartsInYourOrder() {
        let settings = UserSettings(from: Settings.defaultSettings)
        let template = Template.loadTemplates().first { $0.programType == .upperLowerArms }!
        let first = template.createCycle(with: settings)
        let upperA = first.trainingDays.first { $0.dayIndex == 0 }!
        let original = upperA.orderedExercises.map(\.name)
        var order = upperA.orderedExercises
        order.reverse()
        upperA.reorder(order, in: first)

        let next = template.createCycle(with: settings)
        let nextUpperA = next.trainingDays.first { $0.dayIndex == 0 }!
        #expect(nextUpperA.orderedExercises.map(\.name) == original.reversed())
        // Put it back so the app's saved order isn't left changed.
        ExerciseOrder.save(original, program: template.name)
    }

    @Test func newExercisesGoAtTheEnd() {
        let d = day(0, ["A", "B", "C"])
        var order = d.orderedExercises
        order.reverse()
        for (i, e) in order.enumerated() { e.displayOrder = i }
        d.day.append(Exercise(exerciseIndex: 3, name: "D", sets: []))
        #expect(d.orderedExercises.map(\.name) == ["C", "B", "A", "D"])
    }
}
