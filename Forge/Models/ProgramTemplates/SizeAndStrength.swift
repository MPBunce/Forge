//
//  SizeAndStrength.swift
//  Forge
//
//  The size-and-strength splits (Upper Lower and Full Body). Each day opens with heavy
//  compounds: add weight every set up to a last set of 3–5 that's a grinder, and go heavier
//  once you get 5. Then working sets at one weight, then accessories taken to failure. Every
//  lift works through its rep range; add weight when every set reaches the top.
//

import Foundation

enum SizeAndStrength {
    /// `count` sets in a rep range, e.g. 4 × 3–5.
    static func lift(_ name: String, _ count: Int, _ low: Int, _ high: Int) -> TemplateExercise {
        TemplateExercise(name: name, sets: (0..<count).map { index in
            ExerciseSet(setIndex: index, reps: low, isEditable: true, isAmrap: true,
                        amrapTargetReps: low, repRangeTop: high)
        }, canAlterSets: true)
    }

    private typealias S = SizeAndStrength

    /// Upper 1: bench and weighted pull-ups.
    static func upperBench(_ index: Int, incline: String = "Incline Bench Press") -> TrainingDay {
        .template(index, "Upper · Bench", [
            S.lift("Bench Press", 4, 3, 5),
            S.lift("Pull-ups", 4, 5, 8),
            S.lift(incline, 3, 8, 12),
            S.lift("Chest-Supported Row", 3, 8, 12),
            S.lift("Lateral Raises", 3, 12, 15),
            S.lift("Tricep Extensions", 3, 10, 12),
            S.lift("Dumbbell Curls", 3, 10, 12)
        ])
    }

    /// Lower days run: the day's main compound, a variation of the other lower day's
    /// compound, leg accessories, then calves (and abs, with `abs`). Abs go last so
    /// cycles started before they were added still line up slot by slot.
    static func lowerSquat(_ index: Int, abs: String? = nil) -> TrainingDay {
        .template(index, "Lower · Squat", [
            S.lift("Squat", 4, 3, 5),
            S.lift("Romanian Deadlift", 3, 6, 8),
            S.lift("Bulgarian Split Squat", 3, 8, 12),
            S.lift("Leg Curls", 3, 10, 12),
            S.lift("Calf Raises", 3, 12, 15)
        ] + (abs.map { [S.lift($0, 3, 10, 15)] } ?? []))
    }

    static func upperPress(_ index: Int) -> TrainingDay {
        .template(index, "Upper · Press", [
            S.lift("Overhead Press", 4, 3, 5),
            S.lift("Barbell Rows", 4, 6, 8),
            S.lift("Close Grip Bench Press", 3, 6, 8),
            S.lift("Lat Pulldowns", 3, 8, 12),
            S.lift("Dips", 3, 8, 12),
            S.lift("Hammer Curls", 3, 12, 15),
            S.lift("Rear Delt Flys", 3, 10, 12)
        ])
    }

    static func lowerDeadlift(_ index: Int, abs: String? = nil) -> TrainingDay {
        .template(index, "Lower · Deadlift", [
            S.lift("Deadlift", 4, 3, 5),
            S.lift("Front Squat", 3, 6, 8),
            S.lift("Leg Press", 3, 10, 12),
            S.lift("Leg Curls", 3, 6, 8),
            S.lift("Leg Extensions", 3, 10, 12),
            S.lift("Calf Raises", 3, 15, 20)
        ] + (abs.map { [S.lift($0, 3, 10, 15)] } ?? []))
    }

    /// The five-day split's third upper day, led by a heavy incline press.
    static func upperIncline(_ index: Int) -> TrainingDay {
        .template(index, "Upper · Incline", [
            S.lift("Incline Bench Press", 4, 3, 5),
            S.lift("Pull-ups", 4, 5, 8),
            S.lift("Dumbbell Shoulder Press", 3, 8, 12),
            S.lift("Dumbbell Row", 3, 8, 12),
            S.lift("Lateral Raises", 3, 12, 15),
            S.lift("Tricep Push Downs", 3, 10, 12),
            S.lift("Dumbbell Curls", 3, 10, 12)
        ])
    }

    /// Full body, three days: one day each led by squat, bench and deadlift.
    static func threeDay() -> [TrainingDay] { [
        .template(0, "Squat", [
            S.lift("Squat", 4, 3, 5),
            S.lift("Close Grip Bench Press", 4, 6, 8),
            S.lift("Pull-ups", 3, 8, 10),
            S.lift("Romanian Deadlift", 3, 6, 8),
            S.lift("Lateral Raises", 3, 12, 15),
            S.lift("Dumbbell Curls", 3, 10, 12)
        ]),
        .template(1, "Bench", [
            S.lift("Bench Press", 4, 3, 5),
            S.lift("Barbell Rows", 4, 6, 8),
            S.lift("Bulgarian Split Squat", 3, 10, 12),
            S.lift("Dumbbell Shoulder Press", 3, 8, 12),
            S.lift("Leg Curls", 3, 10, 12),
            S.lift("Calf Raises", 3, 12, 15)
        ]),
        .template(2, "Deadlift", [
            S.lift("Deadlift", 4, 3, 5),
            S.lift("Overhead Press", 3, 6, 8),
            S.lift("Front Squat", 3, 6, 8),
            S.lift("Dips", 3, 8, 10),
            S.lift("Lat Pulldowns", 3, 8, 12),
            S.lift("Rear Delt Flys", 3, 8, 12),
            S.lift("Hammer Curls", 3, 8, 12)
        ])
    ] }

    /// Full body, two days: two heavy lifts a day, accessories cut to two sets.
    static func twoDay() -> [TrainingDay] { [
        .template(0, "Squat & Bench", [
            S.lift("Squat", 4, 3, 5),
            S.lift("Bench Press", 4, 3, 5),
            S.lift("Pull-ups", 3, 8, 10),
            S.lift("Romanian Deadlift", 3, 6, 8),
            S.lift("Incline Bench Press", 3, 6, 8),
            S.lift("Lateral Raises", 2, 12, 15),
            S.lift("Dumbbell Curls", 2, 12, 15)
        ]),
        .template(1, "Deadlift & Press", [
            S.lift("Deadlift", 4, 3, 5),
            S.lift("Overhead Press", 4, 3, 5),
            S.lift("Barbell Rows", 3, 6, 8),
            S.lift("Close Grip Bench Press", 3, 6, 8),
            S.lift("Leg Extensions", 2, 10, 12),
            S.lift("Leg Curls", 2, 10, 12),
            S.lift("Tricep Extensions", 2, 10, 12)
        ])
    ] }
}
