//
//  Candito6Week.swift
//  Forge
//
//  Jonnie Candito's 6 Week Strength Program (2013), from his spreadsheet: block periodization
//  squeezed into six weeks, upper/lower, with every main-lift weight a percentage of your
//  real 1RM. Week 1 muscular conditioning, 2 hypertrophy, 3 linear max overload, 4 heavy
//  weight acclimation, 5 intense strength (a 1-4 rep test that projects the new max),
//  6 an optional deload. The spreadsheet's "+5 lb" adjustments are one plate step
//  (5 lb or 2.5 kg).
//

import Foundation

final class Candito6WeekProgram: ProgramProtocol {
    private(set) var trainingDays: [TrainingDay] = []

    func copyTrainingDays() -> [TrainingDay] {
        trainingDays.map { $0.copy() }
    }

    /// One main-lift set: reps (the minimum when `plus`), % of 1RM, and plate steps added.
    private struct S {
        let reps: Int
        let pct: Double
        var steps: Double = 0
        /// As many reps as you can, at least `reps` (ranges like 4-6 and 1-4, and max-rep sets).
        var plus = false
    }

    private let squat: Double, bench: Double, deadlift: Double, step: Double

    init(squat: Double, bench: Double, deadlift: Double, usesKilograms: Bool) {
        self.squat = squat
        self.bench = bench
        self.deadlift = deadlift
        self.step = usesKilograms ? 2.5 : 5
        trainingDays = buildDays()
    }

    // MARK: Building blocks

    private func main(_ name: String, max: Double, _ sets: [S]) -> (String, [ExerciseSet], Bool) {
        let built = sets.enumerated().map { i, s in
            ExerciseSet(setIndex: i, weight: max * s.pct + s.steps * step, reps: s.reps,
                        isEditable: false, isAmrap: s.plus, amrapTargetReps: s.plus ? s.reps : nil)
        }
        return (name, built, false)
    }

    /// Back-off triples you can trim (week 2's MR10 decides how many to keep).
    private func triples(_ count: Int, max: Double, pct: Double, steps: Double) -> (String, [ExerciseSet], Bool) {
        let built = (0..<count).map { i in
            ExerciseSet(setIndex: i, weight: max * pct + steps * step, reps: 3, isEditable: true)
        }
        return ("Squat Triples", built, true)
    }

    private func accessory(_ name: String, _ reps: [Int]) -> (String, [ExerciseSet], Bool) {
        let built = reps.enumerated().map { i, r in ExerciseSet(setIndex: i, reps: r, isEditable: true) }
        return (name, built, true)
    }

    /// Row, dumbbell press and pull-ups, which change scheme from week to week.
    private func accessories(row: [Int], press: [Int], pull: [Int]) -> [(String, [ExerciseSet], Bool)] {
        [accessory("One-Arm Dumbbell Row", row), accessory("Dumbbell Shoulder Press", press), accessory("Pull-ups", pull)]
    }

    private var conditioningAccessories: [(String, [ExerciseSet], Bool)] {
        accessories(row: [10, 10, 8, 6], press: [12, 12, 10, 8], pull: [12, 12, 10, 8])
    }

    // MARK: The six weeks

    private func buildDays() -> [TrainingDay] {
        let benchConditioning = main("Bench Press", max: bench, [S(reps: 10, pct: 0.50), S(reps: 10, pct: 0.675),
                                                                  S(reps: 8, pct: 0.75), S(reps: 6, pct: 0.775)])
        let w2Acc = accessories(row: [10, 8, 8], press: [10, 8, 6], pull: [10, 8, 6])
        let heavyAcc = accessories(row: [6, 6, 6], press: [6, 6, 6], pull: [6, 6, 6])
        let w5Acc = accessories(row: [8, 6, 6], press: [8, 6, 6], pull: [8, 6, 6])

        let weeks: [[(String, [(String, [ExerciseSet], Bool)])]] = [
            // Week 1 - Muscular conditioning
            [
                ("Lower 1", [main("Squat", max: squat, Array(repeating: S(reps: 6, pct: 0.80), count: 4)),
                             main("Deadlift", max: deadlift, Array(repeating: S(reps: 6, pct: 0.80), count: 2))]),
                ("Upper 1", [benchConditioning] + conditioningAccessories),
                ("Upper 2", [benchConditioning] + conditioningAccessories),
                ("Lower 2", [main("Squat", max: squat, Array(repeating: S(reps: 8, pct: 0.70), count: 4)),
                             main("Deadlift", max: deadlift, Array(repeating: S(reps: 8, pct: 0.70), count: 2))]),
                ("Upper 3", [main("Bench Press (Max Reps)", max: bench, [S(reps: 1, pct: 0.80, plus: true)])]
                            + conditioningAccessories),
            ],
            // Week 2 - Hypertrophy
            [
                ("Lower 1", [main("Squat (MR10)", max: squat, [S(reps: 8, pct: 0.80, plus: true)]),
                             triples(5, max: squat, pct: 0.80, steps: 1),
                             accessory("Stiff-Leg Deadlift", [8, 8, 8])]),
                ("Upper 1", [main("Bench Press", max: bench, [S(reps: 10, pct: 0.725), S(reps: 8, pct: 0.775),
                                                              S(reps: 6, pct: 0.80, steps: 1, plus: true)])] + w2Acc),
                ("Lower 2", [main("Squat (MR10)", max: squat, [S(reps: 7, pct: 0.80, steps: 1, plus: true)]),
                             triples(10, max: squat, pct: 0.80, steps: -1),
                             accessory("Stiff-Leg Deadlift", [8, 8, 8])]),
                ("Upper 2", [main("Bench Press", max: bench, [S(reps: 10, pct: 0.725), S(reps: 8, pct: 0.775),
                                                              S(reps: 6, pct: 0.80, steps: 1, plus: true)])] + w2Acc),
                ("Upper 3", [main("Bench Press (Max Reps)", max: bench, [S(reps: 1, pct: 0.80, steps: -1, plus: true)])]
                            + w2Acc),
            ],
            // Week 3 - Linear max overload
            [
                ("Lower 1", [main("Squat", max: squat, Array(repeating: S(reps: 4, pct: 0.85, steps: 1, plus: true), count: 3)),
                             main("Deadlift", max: deadlift, Array(repeating: S(reps: 3, pct: 0.875, plus: true), count: 2))]),
                ("Upper 1", [main("Bench Press", max: bench, Array(repeating: S(reps: 4, pct: 0.85, plus: true), count: 3))]
                            + heavyAcc),
                ("Lower 2", [main("Squat", max: squat, [S(reps: 4, pct: 0.85, steps: 2, plus: true)]),
                             accessory("Stiff-Leg Deadlift", [8])]),
                ("Upper 2", [main("Bench Press", max: bench, Array(repeating: S(reps: 4, pct: 0.85, steps: 1, plus: true), count: 3))]
                            + heavyAcc),
            ],
            // Week 4 - Heavy weight acclimation
            [
                ("Lower 1", [main("Squat", max: squat, [S(reps: 3, pct: 0.90, steps: -1), S(reps: 3, pct: 0.90),
                                                       S(reps: 3, pct: 0.90, steps: 1)]),
                             accessory("Stiff-Leg Deadlift", [6, 6])]),
                ("Upper 1", [main("Bench Press", max: bench, [S(reps: 3, pct: 0.875, steps: -1), S(reps: 3, pct: 0.90, steps: -1),
                                                              S(reps: 3, pct: 0.90)])] + conditioningAccessories),
                ("Lower 2", [main("Squat", max: squat, [S(reps: 3, pct: 0.90, steps: 1), S(reps: 1, pct: 0.95, plus: true)]),
                             main("Deadlift", max: deadlift, [S(reps: 3, pct: 0.90, steps: 1), S(reps: 1, pct: 0.95, plus: true)])]),
                ("Upper 2", [main("Bench Press", max: bench, [S(reps: 3, pct: 0.875), S(reps: 2, pct: 0.90, plus: true),
                                                              S(reps: 1, pct: 0.95, plus: true)])] + conditioningAccessories),
            ],
            // Week 5 - Intense strength: the 1-4 rep sets project your new maxes
            [
                ("Lower 1", [main("Squat", max: squat, [S(reps: 1, pct: 0.975, plus: true)]),
                             main("Deadlift (Light)", max: deadlift, [S(reps: 4, pct: 0.675), S(reps: 4, pct: 0.70),
                                                                      S(reps: 2, pct: 0.725)])]),
                ("Upper 1", [main("Bench Press", max: bench, [S(reps: 1, pct: 0.975, plus: true)])] + w5Acc),
                ("Lower 2", [main("Deadlift", max: deadlift, [S(reps: 1, pct: 0.975, plus: true)])]),
            ],
            // Week 6 - Deload (optional): week 1 without the last upper day
            [
                ("Lower 1 (Deload)", [main("Squat", max: squat, Array(repeating: S(reps: 6, pct: 0.80), count: 4)),
                                      main("Deadlift", max: deadlift, Array(repeating: S(reps: 6, pct: 0.80), count: 2))]),
                ("Upper 1 (Deload)", [benchConditioning] + conditioningAccessories),
                ("Upper 2 (Deload)", [benchConditioning] + conditioningAccessories),
                ("Lower 2 (Deload)", [main("Squat", max: squat, Array(repeating: S(reps: 8, pct: 0.70), count: 4)),
                                      main("Deadlift", max: deadlift, Array(repeating: S(reps: 8, pct: 0.70), count: 2))]),
            ],
        ]

        var days: [TrainingDay] = []
        for (w, week) in weeks.enumerated() {
            for (name, exercises) in week {
                days.append(TrainingDay(
                    dayIndex: days.count,
                    dayName: "Week \(w + 1) - \(name)",
                    day: exercises.enumerated().map { i, e in
                        // Fresh sets for each day; the shared blocks above are reused.
                        Exercise(exerciseIndex: i, name: e.0, canAlterSets: e.2, sets: e.1.map { $0.copyKeepingTargets() })
                    },
                    completedDate: nil
                ))
            }
        }
        return days
    }
}

private extension ExerciseSet {
    func copyKeepingTargets() -> ExerciseSet {
        ExerciseSet(setIndex: setIndex, weight: weight, reps: reps, isEditable: isEditable,
                    isAmrap: isAmrap, amrapTargetReps: amrapTargetReps, repRangeTop: repRangeTop)
    }
}
