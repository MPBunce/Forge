//
//  UpperLowerArms.swift
//  Forge
//
//  Upper / Lower + Arms & Shoulders: Mon Upper A, Tue Lower A, Thu Upper B, Fri Lower B,
//  Sat Arms & Shoulders. Each upper day pairs a heavy press in one plane with a lighter one in
//  the other (bench + dumbbell shoulder press, overhead press + dumbbell bench). Main lifts are
//  straight 3×5 (deadlift 2×5). Each lower day follows its main lift with a variation of the
//  other day's (Romanian deadlift on squat day, front squat 3×8 on deadlift day); everything
//  else works through a rep range.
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
        let hold = { (name: String) in TemplateExercise(name: name, sets: TimedHold.sets(3), canAlterSets: true) }
        trainingDays = [
            .template(0, "Mon · Upper A", [
                main("Bench Press", 3, 5), main("Barbell Row", 3, 5),
                S.lift("Dumbbell Shoulder Press", 3, 8, 12), S.lift("Lat Pulldowns", 3, 8, 12),
                S.lift("Lateral Raises", 3, 12, 15), S.lift("Barbell Curl", 3, 10, 12)
            ]),
            .template(1, "Tue · Lower A", [
                main("Squat", 3, 5), S.lift("Romanian Deadlift", 3, 8, 10), S.lift("Leg Curls", 3, 10, 12),
                S.lift("Standing Calf Raise", 3, 12, 15), hold("Plank")
            ]),
            .template(2, "Thu · Upper B", [
                main("Overhead Press", 3, 5), S.lift("Dumbbell Bench Press", 3, 8, 12),
                S.lift("Pull-ups", 3, 6, 10), S.lift("Seated Cable Row", 3, 10, 12),
                S.lift("Face Pulls", 3, 15, 20), S.lift("Tricep Push Downs", 3, 10, 12)
            ]),
            .template(3, "Fri · Lower B", [
                main("Deadlift", 2, 5), main("Front Squat", 3, 8),
                S.lift("Bulgarian Split Squat", 3, 8, 12), S.lift("Seated Calf Raise", 3, 12, 15),
                S.lift("Hanging Knee Raise", 3, 10, 15)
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
