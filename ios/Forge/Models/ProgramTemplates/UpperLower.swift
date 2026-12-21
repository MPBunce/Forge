//
//  UpperLower.swift
//  Forge
//
//  Created by Matthew Bunce on 2025-06-10.
//
import SwiftData

@Model
class UpperLowerProgram: ProgramProtocol {
    var trainingDays: [TrainingDay]

    func copyTrainingDays() -> [TrainingDay] {
        return trainingDays.map { $0.copy() }
    }

    init() {
        // Upper and lower twice a week for size and strength. Each day opens with heavy
        // compounds built up to a top set of 3–5, then working sets, then accessories to
        // failure. Run two days on, one off, cycling through the four days.
        self.trainingDays = [
            SizeAndStrength.upperBench(0),
            SizeAndStrength.lowerSquat(1),
            SizeAndStrength.upperPress(2),
            SizeAndStrength.lowerDeadlift(3)
        ]
    }
}
