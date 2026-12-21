//
//  nSuns6DayDeadlift.swift
//  Forge
//
//  Created by Matthew Bunce on 2025-06-15.
//

import Foundation
import SwiftData

@Model
class nSunsSixDayDeadliftProgram: ProgramProtocol {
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
            TrainingDay.template(1, "Deadlift + Front Squat", [
                .lift("Deadlift", tuesdayDeadlift(deadlift)),
                .lift("Front Squat", tuesdayFrontSquat(squat)),
                .accessory("Dumbbell Row", 3, reps: 8),
                .accessory("Abs", 3, reps: 15),
            ]),
            TrainingDay.template(2, "OHP + Incline Bench", [
                .lift("Overhead Press", wednesdayOHP(ohp)),
                .lift("Incline Bench Press", wednesdayIncline(bench)),
                .accessory("Chin Ups", 3, reps: 8),
                .accessory("Barbell Curls", 3, reps: 12),
                .accessory("Tricep Push Downs", 3, reps: 12),
            ]),
            TrainingDay.template(3, "Squat + Sumo Deadlift", [
                .lift("Squat", thursdaySquat(squat)),
                .lift("Sumo Deadlift", thursdaySumo(deadlift)),
                .accessory("Dumbbell Row", 3, reps: 8),
                .accessory("Abs", 3, reps: 15),
            ]),
            TrainingDay.template(4, "Bench + Close Grip Bench", [
                .lift("Bench Press", fridayBench(bench)),
                .lift("Close Grip Bench Press", fridayCloseBench(bench)),
                .accessory("Chin Ups", 3, reps: 8),
                .accessory("Barbell Curls", 3, reps: 12),
                .accessory("Tricep Push Downs", 3, reps: 12),
            ]),
            TrainingDay.template(5, "Deadlift + Front Squat", [
                .lift("Deadlift", saturdayDeadlift(deadlift)),
                .lift("Front Squat", saturdayFrontSquat(squat)),
                .accessory("Dumbbell Row", 3, reps: 8),
                .accessory("Abs", 3, reps: 15),
            ]),
        ]
    }

    // MARK: - Main lift sets (percent of training max x reps; + marks as-many-reps-as-possible)

    // 55x8, 65x6, 75x4, 75x4, 75x4, 70x5, 65x6, 60x7, 55x8+
    private static func mondayBench(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.55, 0.65, 0.75, 0.75, 0.75, 0.70, 0.65, 0.60, 0.55],
                          reps: [8, 6, 4, 4, 4, 5, 6, 7, 8], amrap: [8])
    }

    // 45x6, 55x5, 65x3, 65x5, 65x7, 65x4, 65x6, 65x8
    private static func mondayOHP(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.45, 0.55, 0.65, 0.65, 0.65, 0.65, 0.65, 0.65],
                          reps: [6, 5, 3, 5, 7, 4, 6, 8])
    }

    // 75x5, 85x3, 95x1+, 90x3, 85x3, 80x3, 75x3, 70x3, 65x3+
    private static func tuesdayDeadlift(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.75, 0.85, 0.95, 0.90, 0.85, 0.80, 0.75, 0.70, 0.65],
                          reps: [5, 3, 1, 3, 3, 3, 3, 3, 3], amrap: [2, 8])
    }

    // 35x5, 45x5, 55x3, 55x5, 55x7, 55x4, 55x6, 55x8
    private static func tuesdayFrontSquat(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.35, 0.45, 0.55, 0.55, 0.55, 0.55, 0.55, 0.55],
                          reps: [5, 5, 3, 5, 7, 4, 6, 8])
    }

    // 70x5, 80x3, 90x1+, 85x3, 80x3, 75x3, 70x5, 65x5, 60x5+
    private static func wednesdayOHP(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.70, 0.80, 0.90, 0.85, 0.80, 0.75, 0.70, 0.65, 0.60],
                          reps: [5, 3, 1, 3, 3, 3, 5, 5, 5], amrap: [2, 8])
    }

    // 40x6, 50x5, 60x3, 60x5, 60x7, 60x4, 60x6, 60x8
    private static func wednesdayIncline(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.40, 0.50, 0.60, 0.60, 0.60, 0.60, 0.60, 0.60],
                          reps: [6, 5, 3, 5, 7, 4, 6, 8])
    }

    // 75x5, 85x3, 95x1+, 90x3, 85x3, 80x3, 75x5, 70x5, 65x5+
    private static func thursdaySquat(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.75, 0.85, 0.95, 0.90, 0.85, 0.80, 0.75, 0.70, 0.65],
                          reps: [5, 3, 1, 3, 3, 3, 5, 5, 5], amrap: [2, 8])
    }

    // 50x5, 60x5, 70x3, 70x5, 70x7, 70x4, 70x6, 70x8
    private static func thursdaySumo(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.50, 0.60, 0.70, 0.70, 0.70, 0.70, 0.70, 0.70],
                          reps: [5, 5, 3, 5, 7, 4, 6, 8])
    }

    // 65x5, 75x3, 85x1+, 80x3, 75x5, 70x3, 65x5, 60x3, 55x5+
    private static func fridayBench(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.65, 0.75, 0.85, 0.80, 0.75, 0.70, 0.65, 0.60, 0.55],
                          reps: [5, 3, 1, 3, 5, 3, 5, 3, 5], amrap: [2, 8])
    }

    // 40x6, 50x5, 60x3, 60x5, 60x7, 60x4, 60x6, 60x8
    private static func fridayCloseBench(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.40, 0.50, 0.60, 0.60, 0.60, 0.60, 0.60, 0.60],
                          reps: [6, 5, 3, 5, 7, 4, 6, 8])
    }

    // 90x3, 90x3, 90x3+, 90x3, 90x3, 90x3, 90x3, 90x3
    private static func saturdayDeadlift(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.90, 0.90, 0.90, 0.90, 0.90, 0.90, 0.90, 0.90],
                          reps: [3, 3, 3, 3, 3, 3, 3, 3], amrap: [2])
    }

    // 55x3, 55x3, 55x3, 55x3, 55x3, 55x3
    private static func saturdayFrontSquat(_ tm: Double) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [0.55, 0.55, 0.55, 0.55, 0.55, 0.55],
                          reps: [3, 3, 3, 3, 3, 3])
    }
}
