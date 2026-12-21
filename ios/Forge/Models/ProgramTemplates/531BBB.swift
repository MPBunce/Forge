//
//  FiveThreeOneBBB.swift
//  Forge
//
//  Created by Matthew Bunce on 2025-06-15.
//

import Foundation
import SwiftData

@Model
class FiveThreeOneBBBProgram: ProgramProtocol {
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

    /// Four weeks of four days; each main lift is followed by 5x10 of its opposite lift.
    private static func days(bench: Double, squat: Double, deadlift: Double, ohp: Double) -> [TrainingDay] {
        FiveThreeOne.weeks.enumerated().flatMap { week, scheme in
            let suffix = scheme.isDeload ? " (Deload)" : ""
            let name = { (pair: String) in "Week \(week + 1) - \(pair) BBB\(suffix)" }
            return [
                TrainingDay.template(week * 4, name("OHP + Bench"), [
                    .lift("Overhead Press", scheme.sets(ohp)),
                    .lift("Bench Press (BBB)", FiveThreeOne.bbb(bench)),
                    .accessory("Chin Ups", 3, reps: 8),
                    .accessory("Dips", 3, reps: 8),
                    .accessory("Face Pulls", 3, reps: 15),
                ]),
                TrainingDay.template(week * 4 + 1, name("Deadlift + Squat"), [
                    .lift("Deadlift", scheme.sets(deadlift)),
                    .lift("Squat (BBB)", FiveThreeOne.bbb(squat)),
                    .accessory("Hanging Knee Raises", 3, reps: 15),
                    .accessory("Back Extensions", 3, reps: 12),
                ]),
                TrainingDay.template(week * 4 + 2, name("Bench + OHP"), [
                    .lift("Bench Press", scheme.sets(bench)),
                    .lift("Overhead Press (BBB)", FiveThreeOne.bbb(ohp)),
                    .accessory("Barbell Rows", 3, reps: 8),
                    .accessory("Tricep Extensions", 3, reps: 12),
                    .accessory("Barbell Curls", 3, reps: 12),
                    .accessory("Lateral Raises", 3, reps: 15),
                ]),
                TrainingDay.template(week * 4 + 3, name("Squat + Deadlift"), [
                    .lift("Squat", scheme.sets(squat)),
                    .lift("Deadlift (BBB)", FiveThreeOne.bbb(deadlift)),
                    .accessory("Walking Lunges", 3, reps: 10),
                    .accessory("Leg Curls", 3, reps: 12),
                    .accessory("Calf Raises", 4, reps: 12),
                ]),
            ]
        }
    }
}
