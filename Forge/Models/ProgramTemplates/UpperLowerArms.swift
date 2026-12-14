//
//  UpperLowerArms.swift
//  Forge
//
//  Upper / Lower + Arms & Shoulders: Mon Upper A, Tue Lower A, Thu Upper B, Fri Lower B,
//  Sat Arms & Shoulders. Main lifts are straight 3×5 (deadlift 2×5); lighter days are 3×8 at
//  about 85%; everything else works through a rep range.
//

import Foundation

final class UpperLowerArmsProgram: ProgramProtocol {
    let trainingDays: [TrainingDay]

    func copyTrainingDays() -> [TrainingDay] { trainingDays.map { $0.copy() } }

    init() {
        typealias S = SizeAndStrength
        let main = { (name: String, sets: Int, reps: Int) in
            TemplateExercise(name: name, sets: SetScheme.straight(sets, reps: reps), canAlterSets: true)
        }
        let hold = { (name: String) in TemplateExercise.accessory(name, 3, reps: nil) }
        trainingDays = [
            .template(0, "Mon · Upper A", [
                main("Bench Press", 3, 5), main("Barbell Row", 3, 5),
                S.lift("Incline Dumbbell Press", 3, 8, 12), S.lift("Lat Pulldowns", 3, 8, 12),
                S.lift("Lateral Raises", 3, 12, 15), S.lift("Barbell Curl", 3, 10, 12)
            ]),
            .template(1, "Tue · Lower A", [
                main("Squat", 3, 5), S.lift("Romanian Deadlift", 3, 8, 10), S.lift("Leg Press", 3, 10, 12),
                S.lift("Leg Curls", 3, 10, 12), S.lift("Standing Calf Raise", 3, 12, 15), hold("Plank (30–60 sec)")
            ]),
            .template(2, "Thu · Upper B", [
                main("Overhead Press", 3, 5), main("Bench Press (Lighter)", 3, 8),
                S.lift("Pull-ups", 3, 6, 10), S.lift("Seated Cable Row", 3, 10, 12),
                S.lift("Face Pulls", 3, 15, 20), S.lift("Tricep Push Downs", 3, 10, 12)
            ]),
            .template(3, "Fri · Lower B", [
                main("Deadlift", 2, 5), main("Squat (Lighter)", 3, 8),
                S.lift("Bulgarian Split Squat", 3, 8, 12), S.lift("Leg Curls", 3, 10, 12),
                S.lift("Seated Calf Raise", 3, 12, 15), S.lift("Hanging Knee Raise", 3, 10, 15)
            ]),
            .template(4, "Sat · Arms & Shoulders", [
                S.lift("Seated Dumbbell Press", 3, 8, 12), S.lift("Lateral Raises", 4, 12, 15),
                S.lift("Rear Delt Flys", 3, 15, 20), S.lift("EZ-Bar Curl", 3, 8, 12),
                S.lift("Skull Crushers", 3, 8, 12), S.lift("Hammer Curls", 3, 10, 12),
                S.lift("Tricep Push Downs", 3, 10, 12)
            ])
        ]
    }
}
