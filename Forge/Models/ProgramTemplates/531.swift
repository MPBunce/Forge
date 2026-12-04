//
//  531.swift
//  Forge
//
//  Created by Matthew Bunce on 2025-06-15.
//

import Foundation
import SwiftData

@Model
class FiveThreeOneBasicProgram: ProgramProtocol {
    var trainingDays: [TrainingDay]
    var benchTM: Double
    var squatTM: Double
    var deadliftTM: Double
    var ohpTM: Double

    func copyTrainingDays() -> [TrainingDay] {
        return trainingDays.map { $0.copy() }
    }

    init(benchTM: Double, squatTM: Double, deadliftTM: Double, ohpTM: Double) {
        self.benchTM = benchTM
        self.squatTM = squatTM
        self.deadliftTM = deadliftTM
        self.ohpTM = ohpTM
        self.trainingDays = Self.days(bench: benchTM, squat: squatTM, deadlift: deadliftTM, ohp: ohpTM)
    }

    /// Four weeks of four days: OHP, deadlift, bench, squat, each with its own accessories.
    private static func days(bench: Double, squat: Double, deadlift: Double, ohp: Double) -> [TrainingDay] {
        FiveThreeOne.weeks.enumerated().flatMap { week, scheme in
            let suffix = scheme.isDeload ? " (Deload)" : ""
            let name = { (lift: String) in "Week \(week + 1) - \(lift)\(suffix)" }
            return [
                TrainingDay.template(week * 4, name("Overhead Press"), [
                    .lift("Overhead Press", scheme.sets(ohp)),
                    .accessory("Pull Ups", 3, reps: 8),
                    .accessory("Barbell Curls", 3, reps: 12),
                    .accessory("Push Downs", 3, reps: 12),
                    .accessory("Lateral Raises", 3, reps: 15),
                    .accessory("Rear Delts", 3, reps: 15),
                ]),
                TrainingDay.template(week * 4 + 1, name("Deadlift"), [
                    .lift("Deadlift", scheme.sets(deadlift)),
                    .accessory("Front Squat", 4, reps: 6),
                    .accessory("Abs", 3, reps: 15),
                    .accessory("Calfs", 4, reps: 12),
                ]),
                TrainingDay.template(week * 4 + 2, name("Bench Press"), [
                    .lift("Bench Press", scheme.sets(bench)),
                    .accessory("Dumbbell Row", 3, reps: 8),
                    .accessory("Barbell Curls", 3, reps: 12),
                    .accessory("Tricep Extensions", 3, reps: 12),
                    .accessory("Lateral Raises", 3, reps: 15),
                    .accessory("Rear Delt Flys", 3, reps: 15),
                ]),
                TrainingDay.template(week * 4 + 3, name("Squat"), [
                    .lift("Squat", scheme.sets(squat)),
                    .accessory("RDL", 3, reps: 8),
                    .accessory("Calf", 4, reps: 12),
                    .accessory("Abs", 3, reps: 15),
                ]),
            ]
        }
    }
}

/// The 5/3/1 main-lift weeks shared by the basic and BBB programs.
enum FiveThreeOne {
    struct Week {
        let percentages: [Double]
        let reps: [Int]
        let isDeload: Bool

        /// The top set is taken to as many reps as possible, except on the deload.
        func sets(_ tm: Double) -> [ExerciseSet] {
            SetScheme.percent(of: tm, percentages, reps: reps, amrap: isDeload ? [] : [2])
        }
    }

    static let weeks = [
        Week(percentages: [0.65, 0.75, 0.85], reps: [5, 5, 5], isDeload: false), // 5s week
        Week(percentages: [0.70, 0.80, 0.90], reps: [3, 3, 3], isDeload: false), // 3s week
        Week(percentages: [0.75, 0.85, 0.95], reps: [5, 3, 1], isDeload: false), // 5/3/1 week
        Week(percentages: [0.40, 0.50, 0.60], reps: [5, 5, 5], isDeload: true),
    ]

    /// Boring But Big: 5 sets of 10 at 50% of the training max.
    static func bbb(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, Array(repeating: (0.50, 10), count: 5))
    }
}
