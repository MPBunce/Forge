//
//  FullBody.swift
//  Forge
//
//  Barbell full body for size and strength, three-day and two-day versions.
//  The days are in SizeAndStrength.swift.
//

import Foundation

final class FullBodyThreeDayProgram: ProgramProtocol {
    let trainingDays: [TrainingDay]

    func copyTrainingDays() -> [TrainingDay] {
        trainingDays.map { $0.copy() }
    }

    init() {
        trainingDays = SizeAndStrength.threeDay()
    }
}

final class FullBodyTwoDayProgram: ProgramProtocol {
    let trainingDays: [TrainingDay]

    func copyTrainingDays() -> [TrainingDay] {
        trainingDays.map { $0.copy() }
    }

    init() {
        trainingDays = SizeAndStrength.twoDay()
    }
}
