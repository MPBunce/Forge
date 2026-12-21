//
//  UpperLowerFiveDay.swift
//  Forge
//
//  Created by Matthew Bunce on 2025-06-15.
//

import Foundation
import SwiftData

@Model
class FiveDayUpperLowerProgram: ProgramProtocol {
    var trainingDays: [TrainingDay]

    func copyTrainingDays() -> [TrainingDay] {
        return trainingDays.map { $0.copy() }
    }

    init() {
        // The four-day upper and lower split plus a third upper day led by a heavy incline
        // press. Upper 1 uses incline dumbbells so the barbell incline is fresh on day 5.
        // Lower days: main compound, the other lower day's compound as a variation, leg
        // accessories, calves, abs.
        typealias S = SizeAndStrength
        self.trainingDays = [
            S.upperBench(0, incline: "Incline Dumbbell Press"),
            S.lowerSquat(1, abs: "Hanging Leg Raises"),
            S.upperPress(2),
            S.lowerDeadlift(3, abs: "Cable Crunches"),
            S.upperIncline(4)
        ]
    }
}
