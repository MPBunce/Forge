//
//  ProgramInfo.swift
//  Forge
//
//  A short explanation of each built-in program: how often you train and how it works.
//

import Foundation

/// How the program list is grouped, by what someone wants from training.
enum ProgramGroup: String, CaseIterable, Identifiable {
    case beginner = "New to lifting"
    case strength = "Get stronger"
    case muscle = "Build muscle"
    case dumbbells = "Dumbbells only"
    case runners = "For runners"

    var id: Self { self }

    var icon: String {
        switch self {
        case .beginner: "leaf"
        case .strength: "scalemass"
        case .muscle: "figure.strengthtraining.traditional"
        case .dumbbells: "dumbbell"
        case .runners: "figure.run"
        }
    }
}

extension ProgramType {
    var group: ProgramGroup {
        switch self {
        case .greySkull: .beginner
        case .fiveThreeOneBasicProgram, .fiveThreeOneBBBProgram, .nSuns4Days, .nSuns5Days,
             .nSuns6DaysSquat, .nSuns6DaysDeadlift, .candito6Week, .buildingTheMonolith: .strength
        case .upperLowerFourDay, .upperLowerFiveDay, .upperLowerArms, .fullBodyThreeDay, .fullBodyTwoDay, .pushPullLegs, .arnoldProgram, .menzer: .muscle
        case .dumbbellUpperLower, .dumbbellFullBody: .dumbbells
        case .hybridUpperLower: .runners
        }
    }
}

extension ProgramType {
    /// How often you train, for the program list.
    var frequency: String {
        switch self {
        case .fiveThreeOneBasicProgram, .fiveThreeOneBBBProgram: "4 days a week · 4-week cycles"
        case .greySkull: "3 days a week · full body"
        case .arnoldProgram: "6 days a week · each muscle twice"
        case .menzer: "Every 4–7 days · one hard set"
        case .nSuns4Days: "4 days a week"
        case .candito6Week: "3–5 days a week · 6 weeks"
        case .buildingTheMonolith: "3 days a week · 6 weeks"
        case .nSuns5Days: "5 days a week"
        case .nSuns6DaysSquat, .nSuns6DaysDeadlift: "6 days a week"
        case .pushPullLegs: "3 or 6 days a week"
        case .upperLowerFourDay: "4–6 days a week · top sets of 3–5"
        case .upperLowerFiveDay: "5 days a week · top sets of 3–5"
        case .upperLowerArms: "5 days a week · 8 weeks · Mon Tue Thu Fri Sat"
        case .fullBodyThreeDay: "3 days a week · top sets of 3–5"
        case .fullBodyTwoDay: "2 days a week · top sets of 3–5"
        case .hybridUpperLower: "4 days a week · pairs with Hybrid Runs"
        case .dumbbellUpperLower: "4 days a week · 2 sets to failure"
        case .dumbbellFullBody: "3 days a week · 2 sets to failure"
        }
    }

    /// What the program is and how to run it.
    var about: String {
        switch self {
        case .fiveThreeOneBasicProgram:
            "Jim Wendler's 5/3/1. One main lift a day (press, deadlift, bench, squat), worked up to a top set you push for as many reps as you can. Weeks run 5s, 3s, then 5/3/1, with a lighter deload in week 4. Raise your training maxes after each cycle: 5 lb for upper body, 10 lb for lower."
        case .fiveThreeOneBBBProgram:
            "5/3/1 with Boring But Big: the same main-lift sets, followed by 5 sets of 10 at a lighter weight to build size. Four days a week over 4-week cycles, with a deload in week 4. Raise your training maxes after each cycle."
        case .greySkull:
            "John Sheaffer's Greyskull LP, a beginner linear progression. Three full-body days a week. Upper-body days alternate bench and row with overhead press and pull-ups, while the lower-body lift runs squat, deadlift, squat each week. Main lifts are 2 sets of 5 and a last set of as many reps as you can (deadlift is one set); add weight each session, and reset by 10% if you stall."
        case .arnoldProgram:
            "Arnold Schwarzenegger's classic split: chest and back, shoulders and arms, then legs, run twice through the week with Sunday off. High volume with lots of sets per muscle, so it suits lifters with some experience and time to recover."
        case .menzer:
            "Mike Mentzer's Heavy Duty: very few sets, each taken all the way to failure, with long rest between workouts. Train every 4 to 7 days and only add weight or reps when you've fully recovered."
        case .buildingTheMonolith:
            "Jim Wendler's Building the Monolith, 6 weeks of 5/3/1 for size. Monday: squat 5×5 at the top percentage, press with a last set for as many reps as you can, 100 chin-ups, 100 face pulls and 100–200 dips. Wednesday: deadlift, bench 5×5, dumbbell rows (5 sets of 10–20) and 100 curls. Friday: squats and one set of 20 (a safety squat bar is ideal; lower the percentage if you need to, keeping the 5% jumps), sets of 5 on the press, weighted chin-ups, face pulls and 100 shrugs. Wendler says you can move the squats to the end of Friday. Only the first three lifts each day are required. Use a training max lower than you think (85%); the app raises it at week 4. Chin-ups, dips and curls are rep totals: use as many sets as it takes. Do conditioning 3–4 times a week (Prowler, weight-vest walks or the bike, no hills) and eat a lot."
        case .candito6Week:
            "Jonnie Candito's 6 Week Strength Program, for intermediate lifters. Upper and lower days, with every squat, bench and deadlift weight a percentage of your real 1RM (enter true maxes, not training maxes). Each week has its own job: muscular conditioning, hypertrophy, heavy sets of 4–6, triples and singles at 90–95%, then a single all-out set of 1–4 at 97.5% that sets your new maxes, and an optional deload. Five days a week to start, three by week 5. Week 2's MR10 squats are max reps, stopping at 10: on the second one, keep 10 back-off triples for 10 reps, 8 for 8–9, 5 for 7, and none below that. Rest 3–8 minutes on the big lifts, and add weight to the accessories gradually."
        case .nSuns4Days:
            "nSuns, a high-volume progression built on 5/3/1. Each day pairs a main lift with a secondary lift, with 8 or 9 sets each and an as-many-reps-as-you-can set that decides next week's training max. Four days: bench, squat, press and deadlift."
        case .nSuns5Days:
            "nSuns over five days, adding a second bench day. Each day pairs a main lift with a secondary lift; your as-many-reps-as-you-can set on the main lift decides how much to raise its training max next week."
        case .nSuns6DaysSquat:
            "nSuns over six days with an extra squat day, for lifters who want the most squat practice. Very high volume, so it's best for experienced lifters who recover well."
        case .nSuns6DaysDeadlift:
            "nSuns over six days with an extra deadlift day. Very high volume, so it's best for experienced lifters who recover well."
        case .pushPullLegs:
            "Push (chest, shoulders, triceps), pull (back, biceps) and legs. Run it 3 days a week for one hit per muscle, or twice through for 6 days. Add weight or reps when you hit the top of each rep range."
        case .upperLowerFourDay:
            "Upper and lower twice a week for size and strength. Open each day with the big lifts: add weight every set up to a last set of 3–5 that's a real grinder, and once you get 5, go heavier next time. Then working sets at one weight, then accessories taken to failure. Run it two days on, one off, cycling through the four days, or fit the four into your week."
        case .upperLowerFiveDay:
            "The four-day upper and lower split plus a third upper day led by a heavy incline bench. Each lower day runs its main lift, a variation of the other lower day's lift, leg accessories, calves, then abs. Same rules: build each big lift to a top set of 3–5, add weight once you hit 5, and take accessories to failure."
        case .upperLowerArms:
            "Upper A Monday, Lower A Tuesday, Upper B Thursday, Lower B Friday and an arms & shoulders day Saturday, for 8 weeks. Each upper day has a heavy press and a lighter one in the other plane: bench with dumbbell shoulder presses, then overhead press with dumbbell bench. Main lifts (3×5, deadlift 2×5): when you get every rep, add 5 lb to squat and deadlift and 2.5 lb to the upper-body lifts next week. Stalled two weeks running? Take 10% off and build back up. Each lower day pairs its main lift with a variation of the other day's: Romanian deadlifts after squats, front squats (3×8) after deadlifts. Everything else: leave 1–2 reps in the tank and go up when every set hits the top of the range. Rest 2–3 minutes on main lifts, 1–2 on the rest. Saturday is pump work: lighter weights, controlled reps, short rests; pair a curl with a triceps move to save time."
        case .dumbbellUpperLower:
            "Upper and lower twice a week with dumbbells, a pull-up bar and a bench. Two sets per exercise, both to failure. When both sets hit the top of the range, go up a dumbbell size."
        case .fullBodyThreeDay:
            "Three full-body days a week, led by squat, bench and deadlift in turn. Build each heavy lift to a last set of 3–5 that's a grinder and go heavier once you get 5; take accessories to failure. Ideally rest a day between sessions. Short on time? Do the first lifts on the list and cut accessories to one or two hard sets."
        case .fullBodyTwoDay:
            "Two full-body days a week with two heavy lifts each: squat and bench, then deadlift and overhead press. Build each to a last set of 3–5 that's a grinder and go heavier once you get 5. Accessories are two sets taken to failure, since the sessions run long."
        case .dumbbellFullBody:
            "Three full-body workouts a week with dumbbells, a pull-up bar and a bench. Two sets per exercise, both to failure. When both sets hit the top of the range, go up a dumbbell size."
        case .hybridUpperLower:
            "Low-volume, high-intensity lifting for runners. Lower on Monday and Friday, upper on Wednesday and Sunday. Pair it with the Hybrid Runs plan in Training › Running for an easy run Tuesday, a tempo run Thursday and a long run Saturday. The same five lifts each lower day and each upper day, every working set to failure: about 4 sets per muscle group (lower: 4 quads, 4 hamstrings, 4 glutes, 3 abs, 3 calves; upper: 4 chest, 4 back, 3 shoulders, 4 arms). Warm up first, then aim for 8+ reps on compounds and 12+ on accessories. When you beat the target, add weight next time."
        }
    }
}
