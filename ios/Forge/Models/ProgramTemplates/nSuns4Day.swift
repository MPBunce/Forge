//
//  nSuns4Day.swift
//  Forge
//
//  Created by Matthew Bunce on 2025-06-09.
//

import Foundation
import SwiftData

@Model
class nSunsFourDayProgram: ProgramProtocol {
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

    private static func days(bench: Double, squat: Double, deadlift: Double, ohp: Double) -> [TrainingDay] {
        [
            TrainingDay.template(0, "Bench + OHP", [
                .lift("Bench Press", mondayBench(bench)),
                .lift("Overhead Press", mondayOHP(ohp)),
                .accessory("Chin Ups", 3, reps: 8),
                .accessory("Barbell Curls", 3, reps: 12),
                .accessory("Tricep Push Downs", 3, reps: 12),
            ]),
            TrainingDay.template(1, "Squat + Sumo Deadlift", [
                .lift("Squat", tuesdaySquat(squat)),
                .lift("Sumo Deadlift", tuesdaySumo(deadlift)),
                .accessory("Dumbbell Row", 3, reps: 8),
                .accessory("Abs", 3, reps: 15),
            ]),
            TrainingDay.template(2, "Bench + Close Grip Bench", [
                .lift("Bench Press", thursdayBench(bench)),
                .lift("Close Grip Bench Press", thursdayCloseBench(bench)),
                .accessory("Chin Ups", 3, reps: 8),
                .accessory("Barbell Curls", 3, reps: 12),
                .accessory("Tricep Push Downs", 3, reps: 12),
            ]),
            TrainingDay.template(3, "Deadlift + Front Squat", [
                .lift("Deadlift", fridayDeadlift(deadlift)),
                .lift("Front Squat", fridayFrontSquat(squat)),
                .accessory("Dumbbell Row", 3, reps: 8),
                .accessory("Abs", 3, reps: 15),
            ]),
        ]
    }

    // MARK: - Main lift sets (percent of training max x reps; + marks as-many-reps-as-possible)

    // 60x8, 70x6, 75x4, 75x4, 75x4, 70x5, 70x6, 65x7, 60x8+
    private static func mondayBench(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.60, 0.70, 0.75, 0.75, 0.75, 0.70, 0.70, 0.65, 0.60],
                          reps: [8, 6, 4, 4, 4, 5, 6, 7, 8], amrap: [8])
    }

    // 45x6, 55x5, 65x3, 65x5, 65x7, 65x4, 65x6, 65x8
    private static func mondayOHP(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.45, 0.55, 0.65, 0.65, 0.65, 0.65, 0.65, 0.65],
                          reps: [6, 5, 3, 5, 7, 4, 6, 8])
    }

    // 70x5, 75x3, 85x1+, 80x3, 75x3, 70x3, 70x5, 65x5, 60x5+
    private static func tuesdaySquat(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.70, 0.75, 0.85, 0.80, 0.75, 0.70, 0.70, 0.65, 0.60],
                          reps: [5, 3, 1, 3, 3, 3, 5, 5, 5], amrap: [2, 8])
    }

    // 45x5, 55x5, 65x3, 65x5, 65x7, 65x4, 65x6, 65x8
    private static func tuesdaySumo(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.45, 0.55, 0.65, 0.65, 0.65, 0.65, 0.65, 0.65],
                          reps: [5, 5, 3, 5, 7, 4, 6, 8])
    }

    // 70x5, 75x3, 85x1+, 80x3, 75x5, 70x3, 70x5, 65x3, 60x5+
    private static func thursdayBench(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.70, 0.75, 0.85, 0.80, 0.75, 0.70, 0.70, 0.65, 0.60],
                          reps: [5, 3, 1, 3, 5, 3, 5, 3, 5], amrap: [2, 8])
    }

    // 35x6, 45x5, 55x3, 55x5, 55x7, 55x4, 55x6, 55x8
    private static func thursdayCloseBench(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.35, 0.45, 0.55, 0.55, 0.55, 0.55, 0.55, 0.55],
                          reps: [6, 5, 3, 5, 7, 4, 6, 8])
    }

    // 70x5, 75x3, 85x1+, 80x3, 75x3, 70x3, 70x3, 65x3, 60x3+
    private static func fridayDeadlift(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.70, 0.75, 0.85, 0.80, 0.75, 0.70, 0.70, 0.65, 0.60],
                          reps: [5, 3, 1, 3, 3, 3, 3, 3, 3], amrap: [2, 8])
    }

    // 30x5, 40x5, 50x3, 50x5, 50x7, 50x4, 50x6, 50x8
    private static func fridayFrontSquat(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.30, 0.40, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50],
                          reps: [5, 5, 3, 5, 7, 4, 6, 8])
    }
}
