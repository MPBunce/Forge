//
//  ExerciseSwaps.swift
//  Forge
//
//  Forge Plus: swapping a program's exercises for variations when starting a cycle,
//  e.g. Squat → Front Squat. Sets, reps and weights stay as the program sets them.
//

import Foundation

enum ExerciseSwaps {
    /// Programs tag some exercises with a suffix like "Squat (BBB)". Swaps apply to the
    /// lift itself, so the suffix is kept: "Front Squat (BBB)".
    static func split(_ name: String) -> (base: String, suffix: String) {
        guard let open = name.range(of: " (", options: .backwards), name.hasSuffix(")") else {
            return (name, "")
        }
        return (String(name[..<open.lowerBound]), String(name[open.lowerBound...]))
    }

    /// Each lift in the program once, in the order it first appears.
    static func lifts(in days: [TrainingDay]) -> [String] {
        var seen = Set<String>()
        return days.sorted { $0.dayIndex < $1.dayIndex }
            .flatMap { $0.day.sorted { $0.exerciseIndex < $1.exerciseIndex } }
            .map { split($0.name).base }
            .filter { seen.insert($0).inserted }
    }

    /// Renames swapped lifts on each of the given days, keeping any program suffix.
    /// With `retarget`, sets not yet done take the new movement's rep target (rep-range programs);
    /// `program` is a fresh copy of the program, so swapping back restores its own numbers.
    static func apply(_ swaps: [String: String], to days: [TrainingDay],
                      retarget: Bool = false, program: [TrainingDay]? = nil) {
        guard !swaps.isEmpty else { return }
        for day in days {
            for exercise in day.day {
                let (base, suffix) = split(exercise.name)
                guard let replacement = swaps[base], !replacement.isEmpty else { continue }
                exercise.name = replacement + suffix
                guard retarget else { continue }
                let slot = program?.first { $0.dayIndex == day.dayIndex }?
                    .day.first { $0.exerciseIndex == exercise.exerciseIndex }
                let programSets = slot.flatMap { split($0.name).base == replacement ? $0.sets : nil }
                MovementReps.retarget(exercise, to: replacement + suffix, program: programSets)
            }
        }
    }

    /// A swap belongs to one day of the program, not to every day with that lift: changing
    /// Lower A's squat leaves Lower B's lighter squat alone. `day` is the day's place in the
    /// week (programs that run by the week repeat their days, so the swap follows that day each
    /// week) or the day itself in programs without weeks.
    struct Slot: Hashable, Comparable {
        let day: Int
        let lift: String

        static func < (a: Slot, b: Slot) -> Bool { (a.day, a.lift) < (b.day, b.lift) }
    }

    /// Each day's slot position, keyed by `dayIndex`.
    static func positions(in days: [TrainingDay]) -> [Int: Int] {
        let sorted = days.sorted { $0.dayIndex < $1.dayIndex }
        guard sorted.contains(where: { DayPager.week(of: $0) != nil }) else {
            return Dictionary(sorted.map { ($0.dayIndex, $0.dayIndex) }, uniquingKeysWith: { a, _ in a })
        }
        var result: [Int: Int] = [:]
        for page in DayPager.pages(sorted) {
            for (i, day) in page.enumerated() { result[day.dayIndex] = i }
        }
        return result
    }

    /// The program's days as the start screen lists them: the first week (or every day in
    /// programs without weeks), with each lift once per day.
    static func days(in program: [TrainingDay]) -> [(position: Int, name: String, lifts: [String])] {
        let sorted = program.sorted { $0.dayIndex < $1.dayIndex }
        let position = positions(in: sorted)
        var seenDays = Set<Int>()
        return sorted.compactMap { day in
            guard let p = position[day.dayIndex], seenDays.insert(p).inserted else { return nil }
            var seen = Set<String>()
            let lifts = day.day.sorted { $0.exerciseIndex < $1.exerciseIndex }
                .map { split($0.name).base }
                .filter { seen.insert($0).inserted }
            let name = DayPager.shortName(day)
            return (p, name.isEmpty ? "Day \(p + 1)" : name, lifts)
        }
    }

    /// Applies slot swaps: each lift is renamed only on days in its slot. `all` is every day of
    /// the cycle, to place days by week when only some of them are given.
    static func apply(_ swaps: [Slot: String], to days: [TrainingDay], among all: [TrainingDay]? = nil,
                      retarget: Bool = false, program: [TrainingDay]? = nil) {
        guard !swaps.isEmpty else { return }
        let position = positions(in: all ?? days)
        for day in days {
            guard let p = position[day.dayIndex] else { continue }
            let here = Dictionary(swaps.filter { $0.key.day == p }.map { ($0.key.lift, $0.value) },
                                  uniquingKeysWith: { a, _ in a })
            apply(here, to: [day], retarget: retarget, program: program)
        }
    }

    /// Lifts a program has since renamed, keyed by the old full name. A cycle started before the
    /// change still has the old lift, which isn't a swap the lifter made. Upper/Lower + Arms'
    /// Lower B used to have "Squat (Lighter)" where it now has "Front Squat".
    static let renamed = ["Squat (Lighter)": "Front Squat"]

    /// The swaps made in a cycle, worked out by comparing it with a fresh copy of its
    /// program slot by slot. When a lift was swapped part-way through, the latest day's choice wins.
    static func made(in cycle: Cycles, template: Template, settings: UserSettings) -> [Slot: String] {
        let fresh = template.programType.createProgram(with: settings).generateDays(with: settings)
        let position = positions(in: cycle.trainingDays)
        var swaps: [Slot: String] = [:]
        for day in cycle.trainingDays.sorted(by: { $0.dayIndex < $1.dayIndex }) {
            guard let original = fresh.first(where: { $0.dayIndex == day.dayIndex }),
                  let p = position[day.dayIndex] else { continue }
            for exercise in day.day {
                guard let slot = original.day.first(where: { $0.exerciseIndex == exercise.exerciseIndex }) else { continue }
                let was = split(slot.name).base
                let now = split(renamed[exercise.name] ?? exercise.name).base
                let key = Slot(day: p, lift: was)
                if was != now {
                    swaps[key] = now
                } else if swaps[key] != nil {
                    // Swapped back later in the cycle.
                    swaps[key] = nil
                }
            }
        }
        return swaps
    }

    /// The swaps from the most recent cycle of this program, to start the next one the same way.
    static func lastUsed(for template: Template, in cycles: [Cycles], settings: UserSettings) -> [Slot: String] {
        guard let latest = cycles
            .filter({ $0.template == template.name })
            .max(by: { $0.startDate < $1.startDate }) else { return [:] }
        return made(in: latest, template: template, settings: settings)
    }

    /// Common variations for a lift, matched on the words in its name.
    static func alternatives(for lift: String) -> [String] {
        let name = lift.lowercased()
        let options: [String]
        switch true {
        case name.contains("front squat"):
            options = ["Back Squat", "Safety Bar Squat", "Goblet Squat", "Hack Squat"]
        case name.contains("split squat") || name.contains("lunge"):
            options = ["Bulgarian Split Squat", "Dumbbell Split Squat", "Walking Lunges", "Reverse Lunges", "Step-ups", "Goblet Squat"]
        case name.contains("squat"):
            options = ["Front Squat", "Safety Bar Squat", "High Bar Squat", "Low Bar Squat", "Box Squat", "Pause Squat", "Hack Squat", "Leg Press", "Goblet Squat", "Bulgarian Split Squat"]
        case name.contains("sumo"):
            options = ["Deadlift", "Trap Bar Deadlift", "Romanian Deadlift"]
        case name.contains("rdl") || name.contains("romanian") || name.contains("stiff"):
            options = ["Romanian Deadlift", "Stiff-Leg Deadlift", "Good Mornings", "Dumbbell RDL", "Single-Leg Dumbbell RDL", "Back Extensions"]
        case name.contains("deadlift"):
            options = ["Sumo Deadlift", "Trap Bar Deadlift", "Deficit Deadlift", "Block Pull", "Romanian Deadlift"]
        case name.contains("incline"):
            options = ["Incline Bench Press", "Incline Dumbbell Press", "Bench Press", "Landmine Press"]
        case name.contains("close grip"):
            options = ["Bench Press", "Dips", "JM Press", "Floor Press"]
        case name.contains("bench") || name == "dumbbell press":
            options = ["Close Grip Bench Press", "Incline Bench Press", "Dumbbell Bench Press", "Pause Bench Press", "Floor Press", "Larsen Press"]
        case name.contains("overhead press") || name.contains("ohp") || name == "press":
            options = ["Push Press", "Seated Overhead Press", "Dumbbell Shoulder Press", "Z Press", "Landmine Press"]
        case name.contains("row"):
            options = ["Barbell Rows", "Pendlay Rows", "Dumbbell Row", "Chest-Supported Row", "Seal Row", "Cable Rows", "T-Bar Rows"]
        case name.contains("pull") && (name.contains("up") || name.contains("down")) || name.contains("chin"):
            options = ["Pull-ups", "Chin Ups", "Weighted Pullup", "Lat Pulldowns", "Neutral Grip Pull-ups", "Assisted Pull-ups"]
        case name.contains("curl") && !name.contains("leg") && !name.contains("hamstring"):
            options = ["Barbell Curls", "EZ Bar Curls", "Dumbbell Curls", "Hammer Curls", "Incline Curls", "Cable Curls", "Preacher Curls"]
        case name.contains("hip thrust") || name.contains("glute"):
            options = ["Hip Thrust", "Glute Bridge", "Bulgarian Split Squat", "Cable Glute Kickback", "Hip Abduction"]
        case name.contains("leg curl") || name.contains("hamstring"):
            options = ["Leg Curls", "Seated Leg Curls", "Nordic Curls", "Glute-Ham Raises", "Romanian Deadlift"]
        case name.contains("tricep") || name.contains("push down") || name.contains("pushdown") || name.contains("skull") || name == "dips":
            options = ["Tricep Push Downs", "Overhead Tricep Extension", "Skullcrushers", "Dips", "Close Grip Bench Press"]
        case name.contains("lateral") || name.contains("front raise"):
            options = ["Lateral Raises", "Cable Lateral Raises", "Machine Lateral Raises", "Upright Rows"]
        case name.contains("rear delt") || name.contains("face pull"):
            options = ["Face Pulls", "Rear Delt Flys", "Reverse Pec Deck", "Band Pull-Aparts"]
        case name.contains("calf"):
            options = ["Calf Raises", "Seated Calf Raises", "Leg Press Calf Raises", "Single-Leg Calf Raises"]
        case name.contains("leg press") || name.contains("leg extension"):
            options = ["Leg Press", "Hack Squat", "Leg Extensions", "Goblet Squat", "Bulgarian Split Squat"]
        case name.contains("abs") || name.contains("plank") || name.contains("raise") || name.contains("crunch"):
            options = ["Hanging Leg Raises", "Hanging Knee Raises", "Ab Wheel", "Cable Crunches", "Plank"]
        case name.contains("shrug"):
            options = ["Dumbbell Shrugs", "Barbell Shrugs", "Farmer's Carry"]
        default:
            options = []
        }
        // "Pull-ups" and "Pull-up" are the same lift; don't offer what it already is.
        return options.filter { PersonalBests.key($0) != PersonalBests.key(lift) }
    }
}
