//
//  SetSchemes.swift
//  Forge
//
//  Default set prescriptions for templates that don't calculate weights from
//  training maxes. Weights are left blank (and editable) for the lifter to fill in.
//

import Foundation

enum SetScheme {
    /// `count` sets of `reps` (nil for timed holds like planks, logged by the lifter).
    static func straight(_ count: Int, reps: Int?) -> [ExerciseSet] {
        (0..<count).map { ExerciseSet(setIndex: $0, reps: reps, isEditable: true) }
    }

    /// `count` sets of `reps`, the last taken to as many reps as possible (e.g. Greyskull's 2x5, 1x5+).
    static func lastSetAmrap(_ count: Int, reps: Int) -> [ExerciseSet] {
        (0..<count).map { index in
            let isAmrap = index == count - 1
            return ExerciseSet(
                setIndex: index,
                reps: reps,
                isEditable: true,
                isAmrap: isAmrap,
                amrapTargetReps: isAmrap ? reps : nil
            )
        }
    }

    /// `count` working sets, each taken to failure; `reps` is the target to beat.
    /// Two-sets-to-failure programs run their compound lifts 8–15: with that few sets,
    /// a wider range lets the weight stay put longer. Called once their days are built.
    static func widenCompoundRanges(in days: [TrainingDay]) {
        for exercise in days.flatMap(\.day) where MovementReps.kind(of: exercise.name) == .compound {
            for set in exercise.sets where set.isAmrap && set.amrapTargetReps == 8 && set.repRangeTop == nil {
                set.repRangeTop = 15
            }
        }
    }

    static func toFailure(_ count: Int, reps: Int) -> [ExerciseSet] {
        (0..<count).map { index in
            ExerciseSet(setIndex: index, reps: reps, isEditable: true, isAmrap: true, amrapTargetReps: reps)
        }
    }

    /// A single tick-off item, like a run, with no reps or weight to log.
    static func session() -> [ExerciseSet] {
        [ExerciseSet(setIndex: 0, reps: nil, isEditable: true)]
    }

    /// Locked sets at percentages of a training max; `amrap` holds the indices taken to as many reps
    /// as possible. Weights are exact; Template.createCycle rounds them to the lifter's plates and bar.
    static func percent(of tm: Double, _ sets: [(Double, Int)], amrap: Set<Int> = []) -> [ExerciseSet] {
        sets.enumerated().map { index, set in
            let isAmrap = amrap.contains(index)
            return ExerciseSet(setIndex: index, weight: tm * set.0, reps: set.1, isEditable: false,
                               isAmrap: isAmrap, amrapTargetReps: isAmrap ? set.1 : nil)
        }
    }

    /// Pairs percentages with reps, for tables written as two rows.
    static func percent(of tm: Double, _ percentages: [Double], reps: [Int], amrap: Set<Int> = []) -> [ExerciseSet] {
        percent(of: tm, Array(zip(percentages, reps)), amrap: amrap)
    }
}

/// One exercise in a template day: the program's own lifts are locked, accessories can be changed.
struct TemplateExercise {
    let name: String
    let sets: [ExerciseSet]
    let canAlterSets: Bool

    static func lift(_ name: String, _ sets: [ExerciseSet]) -> TemplateExercise {
        TemplateExercise(name: name, sets: sets, canAlterSets: false)
    }

    static func accessory(_ name: String, _ count: Int, reps: Int?) -> TemplateExercise {
        TemplateExercise(name: name, sets: SetScheme.straight(count, reps: reps), canAlterSets: true)
    }
}

extension TrainingDay {
    /// A template day, numbering its exercises in order.
    static func template(_ index: Int, _ name: String, _ exercises: [TemplateExercise]) -> TrainingDay {
        TrainingDay(dayIndex: index, dayName: name, day: exercises.enumerated().map { i, e in
            Exercise(exerciseIndex: i, name: e.name, canAlterSets: e.canAlterSets, sets: e.sets)
        })
    }
}
