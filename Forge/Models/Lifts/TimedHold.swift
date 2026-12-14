//
//  TimedHold.swift
//  Forge
//
//  Static holds, like planks, wall sits and dead hangs, are timed instead of counted.
//  Their sets keep seconds in `reps`, so ranges, targets and "go up next time" all work
//  the same way, just read as "30–60 sec". Forge knows the common holds by name; any
//  exercise can be switched to or from a hold, and that choice follows the exercise.
//

import Foundation

enum TimedHold {
    /// Lift keys (see `PersonalBests.key`) that are holds unless the lifter says otherwise.
    private static let holds = ["plank", "wallsit", "deadhang", "barhang", "activehang",
                                "hollowhold", "hollowbody", "archhold", "supermanhold", "bridgehold",
                                "isohold", "hold"]
    private static let overridesKey = "timedHoldOverrides"

    /// The usual range for a hold, in seconds.
    static let defaultRange = (low: 30, high: 60)

    static func isTimed(_ name: String) -> Bool {
        overrides[PersonalBests.key(name)] ?? looksLikeHold(name)
    }

    /// Whether the name is a hold Forge knows, before any choice the lifter has made.
    static func looksLikeHold(_ name: String) -> Bool {
        let key = PersonalBests.key(name)
        // "L-Sit" is matched whole, so a barbell sit-up ("barbellsitup") isn't caught.
        return holds.contains { key.contains($0) } || key == "lsit" || key.hasSuffix("lsithold")
    }

    /// Marks an exercise as a hold (or not) from now on, wherever it appears.
    static func setTimed(_ name: String, _ timed: Bool) {
        var all = overrides
        all[PersonalBests.key(name)] = timed
        UserDefaults.standard.set(all, forKey: overridesKey)
    }

    private static var overrides: [String: Bool] {
        UserDefaults.standard.dictionary(forKey: overridesKey) as? [String: Bool] ?? [:]
    }

    /// `count` holds of `low`–`high` seconds: go up once every hold reaches the top.
    static func sets(_ count: Int, _ low: Int = defaultRange.low, _ high: Int = defaultRange.high) -> [ExerciseSet] {
        (0..<count).map { index in
            ExerciseSet(setIndex: index, reps: low, isEditable: true, isAmrap: true,
                        amrapTargetReps: low, repRangeTop: high)
        }
    }

    /// Points the sets not yet done at a hold's range, or back to reps, after switching.
    /// Back to reps in a straight-set program, they become plain sets of the bottom number.
    static func convert(_ exercise: Exercise, toTimed timed: Bool, ranges: Bool) {
        let range = timed ? defaultRange : (MovementReps.range(for: exercise.name) ?? (8, 12))
        for set in exercise.sets where set.completionStatus == .notStarted {
            guard timed || ranges else {
                set.isAmrap = false
                set.amrapTargetReps = nil
                set.repRangeTop = nil
                set.reps = range.low
                continue
            }
            set.isAmrap = true
            set.amrapTargetReps = range.low
            set.reps = range.low
            set.repRangeTop = range.high
        }
    }

    /// "45 sec" or "1:30".
    static func text(_ seconds: Int) -> String {
        seconds < 60 ? "\(seconds) sec" : String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// "30–60 sec".
    static func rangeText(_ low: Int, _ high: Int) -> String {
        high >= 60 && low >= 60 ? "\(text(low))–\(text(high))" : "\(low)–\(high) sec"
    }

    static func rangeText(of set: ExerciseSet) -> String {
        rangeText(set.amrapTargetReps ?? 0, Progression.top(of: set))
    }
}
