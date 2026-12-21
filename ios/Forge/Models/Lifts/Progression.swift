//
//  Progression.swift
//  Forge
//
//  Double progression: sets have a rep range (5–8). Once every set reaches the top of it,
//  the weight goes up next time and the reps start again from the bottom. Programs that
//  work from training maxes (5/3/1, nSuns) or add weight every session (Greyskull) have
//  their own rules, so they're left alone.
//

import Foundation

enum Progression {
    /// Whether a cycle's program progresses by working through a rep range.
    static func usesRepRanges(_ cycle: Cycles) -> Bool {
        guard let template = Template.named(cycle.template) else { return true }   // custom templates
        return !template.programType.usesTrainingMaxes && template.programType != .greySkull
    }

    /// The top of the range for a target: 5 → 8, 8 → 12, 12 → 20.
    static func top(forTarget target: Int) -> Int {
        if target < 8 { return target + 3 }
        if target < 12 { return target + 4 }
        return target + 8
    }

    /// "5–8"
    static func rangeText(forTarget target: Int) -> String {
        "\(target)–\(top(forTarget: target))"
    }

    /// A set's top: the one the user chose, or the usual top for its target.
    static func top(of set: ExerciseSet) -> Int {
        set.repRangeTop ?? top(forTarget: set.amrapTargetReps ?? 0)
    }

    static func rangeText(of set: ExerciseSet) -> String {
        "\(set.amrapTargetReps ?? 0)–\(top(of: set))"
    }

    /// Sets every set not yet done to a range, e.g. 6–10. Straight sets become ranged.
    static func setRange(_ low: Int, _ high: Int, on exercise: Exercise) {
        for set in exercise.sets where set.completionStatus == .notStarted {
            set.isAmrap = true
            set.amrapTargetReps = low
            set.reps = low
            set.repRangeTop = high == top(forTarget: low) ? nil : high
        }
    }

    enum Mode {
        /// Rep-range programs: every set at the top of its range.
        case ranges
        /// Accessories in training-max programs (and Greyskull's lifts): every set done,
        /// with a weight logged, at the reps written.
        case straight
    }

    /// How a lift progresses, or nil when the program's training maxes look after it
    /// (5/3/1 and nSuns main lifts).
    static func mode(for exercise: Exercise?, in cycle: Cycles) -> Mode? {
        if usesRepRanges(cycle) { return .ranges }
        // Holds always work up through a time range, then add weight, whatever the program.
        if let exercise, TimedHold.isTimed(exercise.name), exercise.sets.contains(where: { $0.isAmrap }) { return .ranges }
        guard let exercise, exercise.canAlterSets else { return nil }
        return .straight
    }

    static func earnedIncrease(_ sets: [ExerciseSet], mode: Mode) -> Bool {
        switch mode {
        case .ranges:
            return earnedIncrease(sets)
        case .straight:
            guard !sets.isEmpty else { return false }
            return sets.allSatisfy { set in
                set.completionStatus == .completedSuccessfully && set.weight != nil
                    && (set.reps ?? 0) >= (set.amrapTargetReps ?? 0)
            }
        }
    }

    /// Every ranged set done, each at the top of its range.
    static func earnedIncrease(_ sets: [ExerciseSet]) -> Bool {
        let ranged = sets.filter { $0.isAmrap && $0.amrapTargetReps != nil }
        guard !ranged.isEmpty else { return false }
        return ranged.allSatisfy { set in
            set.completionStatus == .completedSuccessfully && (set.reps ?? 0) >= top(of: set)
        }
    }
}

/// Forge Plus: lighter sets that build up to the working weight, about 40%, 60% and 80%
/// of it, plus the empty bar for barbell lifts.
enum WarmUp {
    struct Step: Equatable {
        let weight: Double
        let reps: Int
    }

    static func steps(to working: Double, bar: Double, smallest: Double, isBarbell: Bool) -> [Step] {
        let increment = max(smallest * 2, 0.5)
        let floor = isBarbell ? bar : increment
        // Too light to need a ramp.
        guard working >= (isBarbell ? bar * 1.5 : increment * 4) else { return [] }
        var steps: [Step] = isBarbell ? [Step(weight: bar, reps: 5)] : []
        for (share, reps) in [(0.4, 5), (0.6, 3), (0.8, 2)] {
            let raw = working * share
            let rounded = max(floor, (raw / increment).rounded(.down) * increment)
            let previous = steps.last?.weight ?? 0
            guard (rounded < working) && (rounded > previous) else { continue }
            steps.append(Step(weight: rounded, reps: reps))
        }
        return steps
    }

    /// Dumbbell, cable and machine work doesn't start from an empty bar.
    static func isBarbell(_ name: String) -> Bool {
        let lower = name.lowercased()
        return !["dumbbell", "db ", "cable", "machine", "pulldown", "leg press", "kettlebell", "goblet"]
            .contains { lower.contains($0) }
    }
}

/// Forge Plus: a note on a lift, shown each time it comes up ("Seat at 4", "Left shoulder: go light").
enum ExerciseNotes {
    private static let key = "exerciseNotes"

    static func note(for name: String) -> String? {
        let all = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        return all[PersonalBests.key(name)].flatMap { $0.isEmpty ? nil : $0 }
    }

    static func setNote(_ text: String, for name: String) {
        var all = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        all[PersonalBests.key(name)] = trimmed.isEmpty ? nil : trimmed
        UserDefaults.standard.set(all, forKey: key)
    }
}

/// Rep ranges belong to the exercise, so a swap in a rep-range program brings its own range:
/// barbell lifts and weighted pull-ups/dips 5–8, single-leg, dumbbell and other compound
/// lifts 8–12, isolation work 12–20, holds 30–60 seconds. A range the lifter sets for an
/// exercise is remembered and used from then on, wherever that exercise comes up.
enum MovementReps {
    enum Kind: Equatable { case heavy, compound, isolation }

    static func kind(of name: String) -> Kind? {
        let n = " " + ExerciseSwaps.split(name).base.lowercased() + " "
        func has(_ words: String...) -> Bool { words.contains { n.contains($0) } }

        if has("curl", "raise", " fly", "flye", "extension", "pushdown", "push down", "kickback", "shrug",
               "face pull", "pullover", "crunch", "plank", "calf", "wrist", "pec deck", "ab wheel", "rollout") {
            return .isolation
        }
        let free = has("dumbbell", " db ", "kettlebell", "goblet", "single-leg", "single leg", "one-arm", "one arm",
                       "split", "lunge", "step-up", "step up", "machine", "cable", "smith", "landmine")
        if !free, has("squat", "deadlift", "bench press", "overhead press", "military press", "barbell row",
                      "pendlay", "push press"), !has("romanian", "rdl", "hack") {
            return .heavy
        }
        // Pull-ups, chin-ups and dips are hard to do 15 of; treat them like the heavy lifts.
        if has("pull-up", "pull up", "pullup", "chin-up", "chin up", "chinup", " dip") {
            return .heavy
        }
        if has("press", "row", "squat", "lunge", "split", "step-up", "step up", "pull-up", "pull up", "pullup",
               "chin-up", "chin up", "chinup", "dip", "push-up", "push up", "pushup", "pulldown", "pull down",
               "deadlift", "rdl", "thrust", "bridge", "good morning", "inverted row") {
            return .compound
        }
        return nil
    }

    /// The movement's usual range, or nil when Forge doesn't recognise it.
    static func range(for name: String) -> (low: Int, high: Int)? {
        saved(for: name) ?? usualRange(for: name)
    }

    /// The movement's usual range, ignoring any the lifter has set.
    static func usualRange(for name: String) -> (low: Int, high: Int)? {
        if TimedHold.isTimed(name) { return TimedHold.defaultRange }
        return switch kind(of: name) {
        case .heavy: (5, 8)
        case .compound: (8, 12)
        case .isolation: (12, 20)
        case nil: nil
        }
    }

    /// The bottom of the movement's range.
    static func target(for name: String) -> Int? { range(for: name)?.low }

    // MARK: Ranges the lifter sets

    private static let savedKey = "exerciseRepRanges"

    /// "Squat (Lighter)" keeps its own range apart from "Squat".
    private static func savedName(_ name: String) -> String {
        let (base, suffix) = ExerciseSwaps.split(name)
        return PersonalBests.key(base) + suffix.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    static func saved(for name: String) -> (low: Int, high: Int)? {
        let all = UserDefaults.standard.dictionary(forKey: savedKey) as? [String: [Int]] ?? [:]
        guard let pair = all[savedName(name)], pair.count == 2 else { return nil }
        return (pair[0], pair[1])
    }

    /// Remembers a range for an exercise; its usual range forgets it again.
    static func save(_ low: Int, _ high: Int, for name: String) {
        var all = UserDefaults.standard.dictionary(forKey: savedKey) as? [String: [Int]] ?? [:]
        if let usual = usualRange(for: name), usual == (low, high) {
            all[savedName(name)] = nil
        } else {
            all[savedName(name)] = [low, high]
        }
        UserDefaults.standard.set(all, forKey: savedKey)
    }

    /// A new cycle: the ranges the lifter has set win over the program's.
    static func applySaved(to days: [TrainingDay]) {
        for exercise in days.flatMap(\.day) {
            guard let range = saved(for: exercise.name) else { continue }
            for set in exercise.sets where set.isAmrap && set.amrapTargetReps != nil {
                set.amrapTargetReps = range.low
                set.reps = range.low
                set.repRangeTop = range.high
            }
        }
    }

    /// Points the sets not yet done at a new lift. Swapping back to the program's own lift
    /// (`program` holds its sets) restores the program's numbers, straight sets included;
    /// otherwise the sets take the new exercise's range, so a 3×5 squat becomes 8–12
    /// split squats.
    static func retarget(_ exercise: Exercise, to name: String, program: [ExerciseSet]? = nil) {
        let todo = exercise.sets.filter { $0.completionStatus == .notStarted && ($0.isAmrap || $0.reps != nil) }
        if let program, let first = program.first {
            let ordered = program.sorted { $0.setIndex < $1.setIndex }
            for set in todo {
                let match = ordered.first { $0.setIndex == set.setIndex } ?? first
                set.isAmrap = match.isAmrap
                set.amrapTargetReps = match.amrapTargetReps
                set.repRangeTop = match.repRangeTop
                set.reps = match.reps
            }
            return
        }
        guard let range = Self.range(for: name) else { return }
        for set in todo {
            set.isAmrap = true
            set.amrapTargetReps = range.low
            set.reps = range.low
            set.repRangeTop = range.high
        }
    }

    /// Gives a program's sets the movement's top when the program's target matches it,
    /// e.g. a split squat written at 8 reps runs 8–12. Other targets keep the usual top.
    static func applyTops(to days: [TrainingDay]) {
        for exercise in days.flatMap(\.day) {
            guard let range = usualRange(for: exercise.name) else { continue }
            // A set with its own top (from the program) keeps it.
            for set in exercise.sets where set.isAmrap && set.amrapTargetReps == range.low && set.repRangeTop == nil {
                set.repRangeTop = range.high == Progression.top(forTarget: range.low) ? nil : range.high
            }
        }
    }
}
