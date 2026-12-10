//
//  BuildingTheMonolith.swift
//  Forge
//
//  Jim Wendler's Building the Monolith, as written on jimwendler.com ("Building the
//  Monolith – 5/3/1 for Size"): six weeks, three days a week. Percentages are of the
//  training max, which Wendler says to set low (85%). The waves run 70/80/90, 65/75/85,
//  75/85/95 and repeat; the training maxes are adjusted at week 4.
//

import Foundation

final class BuildingTheMonolithProgram: ProgramProtocol {
    private(set) var trainingDays: [TrainingDay] = []

    func copyTrainingDays() -> [TrainingDay] {
        trainingDays.map { $0.copy() }
    }

    /// The three working percentages for each week, repeated after three weeks.
    private static let waves: [[Double]] = [[0.70, 0.80, 0.90], [0.65, 0.75, 0.85], [0.75, 0.85, 0.95]]
    /// Friday's 20-rep squat, by week (5% jumps, with a step back in week 4).
    private static let twentyRepSquat: [Double] = [0.45, 0.55, 0.55, 0.50, 0.65, 0.70]
    /// Friday's press: sets of 5 at a percentage, by week.
    private static let fridayPress: [(sets: Int, pct: Double)] = [(10, 0.70), (10, 0.50), (10, 0.75),
                                                                  (12, 0.60), (15, 0.65), (12, 0.75)]

    /// The first two percentages once each, then the top one `top` times, all for 5.
    private static func ramp(_ tm: Double, _ p: [Double], top: Int) -> [ExerciseSet] {
        SetScheme.percent(of: tm, [(p[0], 5), (p[1], 5)] + Array(repeating: (p[2], 5), count: top))
    }

    init(squat: Double, bench: Double, deadlift: Double, press: Double, usesKilograms: Bool) {
        let small = usesKilograms ? 2.5 : 5.0
        trainingDays = (0..<6).flatMap { week -> [TrainingDay] in
            // Week 4 adjusts the training maxes: one step upper body, two lower.
            let raise = week >= 3 ? 1.0 : 0
            let sq = squat + raise * small * 2, dl = deadlift + raise * small * 2
            let bp = bench + raise * small, ohp = press + raise * small
            let p = Self.waves[week % 3]
            let friday = Self.fridayPress[week]
            let name = { (day: String) in "Week \(week + 1) - \(day)" }
            return [
                .template(week * 3, name("Squat & Press"), [
                    .lift("Squat", Self.ramp(sq, p, top: 5)),
                    .lift("Overhead Press", SetScheme.percent(of: ohp, [(p[0], 5), (p[1], 5), (p[2], 5), (p[0], 5)], amrap: [3])),
                    .accessory("Chin-ups", 10, reps: 10),
                    .accessory("Face Pulls", 5, reps: 20),
                    .accessory("Dips", 10, reps: 15)
                ]),
                .template(week * 3 + 1, name("Deadlift & Bench"), [
                    .lift("Deadlift", Self.ramp(dl, p, top: 3)),
                    .lift("Bench Press", Self.ramp(bp, p, top: 5)),
                    .accessory("Dumbbell Row", 5, reps: 10),
                    .accessory("Dumbbell Curls", 5, reps: 20)
                ]),
                .template(week * 3 + 2, name("Squat, 20-Rep Squat & Press"), [
                    .lift("Squat", SetScheme.percent(of: sq, [(p[0], 5), (p[1], 5), (p[2], 5)])),
                    .lift("Squat (20 Reps)", SetScheme.percent(of: sq, [(Self.twentyRepSquat[week], 20)])),
                    .lift("Overhead Press", SetScheme.percent(of: ohp, Array(repeating: (friday.pct, 5), count: friday.sets))),
                    .accessory("Weighted Chin-ups", 5, reps: 5),
                    .accessory("Face Pulls", 5, reps: 20),
                    .accessory("Shrugs", 5, reps: 20)
                ])
            ]
        }
    }
}
