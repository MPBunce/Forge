import SwiftUI
import Foundation
import SwiftData

// MARK: - Set Completion Status
enum SetCompletionStatus: String, Codable, CaseIterable {
    case notStarted = "not_started"
    case completedSuccessfully = "completed_successfully"
    case failed = "failed"
}

@Model
class ExerciseSet {
    var setIndex: Int = 0
    var weight: Double?
    var reps: Int?
    var isEditable: Bool = true
    var isAmrap: Bool = false
    var amrapTargetReps: Int?
    /// The top of a rep range the user set themselves; nil uses the usual top for the target.
    var repRangeTop: Int?
    var completionStatus: SetCompletionStatus = SetCompletionStatus.notStarted
    var exercise: Exercise?
    
    init(setIndex: Int, weight: Double? = nil, reps: Int? = nil, isEditable: Bool = true, isAmrap: Bool = false, amrapTargetReps: Int? = nil, repRangeTop: Int? = nil, completionStatus: SetCompletionStatus = .notStarted) {
        self.repRangeTop = repRangeTop
        self.setIndex = setIndex
        self.weight = weight
        self.reps = reps
        self.isEditable = isEditable
        self.isAmrap = isAmrap
        self.amrapTargetReps = amrapTargetReps
        self.completionStatus = completionStatus
    }
    
    func copy() -> ExerciseSet {
        return ExerciseSet(
            setIndex: setIndex,
            weight: weight,
            reps: reps,
            isEditable: isEditable,
            isAmrap: isAmrap,
            amrapTargetReps: amrapTargetReps,
            repRangeTop: repRangeTop,
            completionStatus: .notStarted // Reset completion status on copy
        )
    }
    
    // Convenience methods
    func markAsCompleted() {
        completionStatus = .completedSuccessfully
    }
    
    func markAsFailed() {
        completionStatus = .failed
    }
    
    func reset() {
        completionStatus = .notStarted
    }

    /// Tap cycle used everywhere a set is toggled: not started -> done -> failed -> not started.
    func cycleStatus() {
        switch completionStatus {
        case .notStarted: markAsCompleted()
        case .completedSuccessfully: markAsFailed()
        case .failed: reset()
        }
    }

    var isCompleted: Bool {
        return completionStatus != .notStarted
    }
    
    var wasSuccessful: Bool {
        return completionStatus == .completedSuccessfully
    }
}

@Model
class Exercise {
    /// The exercise's slot in the program. Swaps are worked out slot by slot, so this
    /// never changes when the lifter reorders the day; `displayOrder` does.
    var exerciseIndex: Int = 0
    /// Where the lifter has moved it on the day, or nil for the program's order.
    var displayOrder: Int? = nil
    var name: String = ""
    var canAlterSets: Bool = true  // Combined add/delete permission
    @Relationship(deleteRule: .cascade, originalName: "sets", inverse: \ExerciseSet.exercise)
    var storedSets: [ExerciseSet]? = []
    var sets: [ExerciseSet] {
        get { storedSets ?? [] }
        set { storedSets = newValue }
    }
    var trainingDay: TrainingDay?
    
    init(exerciseIndex: Int, name: String, canAlterSets: Bool = true, sets: [ExerciseSet]) {
        self.exerciseIndex = exerciseIndex
        self.name = name
        self.canAlterSets = canAlterSets
        self.storedSets = sets
    }
    
    func copy() -> Exercise {
        let copiedSets = sets.map { $0.copy() }
        let copy = Exercise(
            exerciseIndex: exerciseIndex,
            name: name,
            canAlterSets: canAlterSets,
            sets: copiedSets
        )
        copy.displayOrder = displayOrder
        return copy
    }
    
    /// SwiftData does not preserve the order of to-many relationships, so always read sets through this.
    var orderedSets: [ExerciseSet] {
        sets.sorted { $0.setIndex < $1.setIndex }
    }

    // MARK: - Set Management Methods
    func addSet(isEditable: Bool = true, isAmrap: Bool = false) -> ExerciseSet? {
        guard canAlterSets else { return nil }
        
        let newSet = ExerciseSet(
            setIndex: sets.count,
            isEditable: isEditable,
            isAmrap: isAmrap
        )
        sets.append(newSet)
        return newSet
    }
    
    func deleteSet(at index: Int) -> Bool {
        guard canAlterSets && index >= 0 && index < sets.count else { return false }
        
        sets.remove(at: index)
        
        // Reindex remaining sets
        for (newIndex, set) in sets.enumerated() {
            set.setIndex = newIndex
        }
        
        return true
    }
    
    func canDeleteSet(at index: Int) -> Bool {
        return canAlterSets && index >= 0 && index < sets.count
    }
    
    // MARK: - Convenience methods for exercise completion
    var completedSetsCount: Int {
        return sets.filter { $0.isCompleted }.count
    }
    
    var successfulSetsCount: Int {
        return sets.filter { $0.wasSuccessful }.count
    }
    
    var failedSetsCount: Int {
        return sets.filter { $0.completionStatus == .failed }.count
    }
    
    var isFullyCompleted: Bool {
        return sets.allSatisfy { $0.isCompleted }
    }
    
    var completionPercentage: Double {
        guard !sets.isEmpty else { return 0.0 }
        return Double(completedSetsCount) / Double(sets.count)
    }
    
    // MARK: - Additional validation properties
    var hasAmrapSets: Bool {
        return sets.contains { $0.isAmrap }
    }
    
    var editableSetsCount: Int {
        return sets.filter { $0.isEditable }.count
    }
    
    var nonEditableSetsCount: Int {
        return sets.filter { !$0.isEditable }.count
    }
}

@Model
class TrainingDay {
    var dayIndex: Int = 0
    var dayName: String = ""

    /// The name to show, always numbered: "Day 2 · Pull", or "Week 3 · Day 1 · Squat" in
    /// programs that run by the week. Cycles saved with "Mon · Upper" read "Day 1 · Upper".
    var displayName: String {
        if let cycle {
            return DayPager.title(for: self, in: cycle.trainingDays.sorted { $0.dayIndex < $1.dayIndex })
        }
        guard let r = dayName.range(of: #"^(Mon|Tue|Wed|Thu|Fri|Sat|Sun)\s*·\s*"#, options: .regularExpression) else {
            return dayName
        }
        let rest = String(dayName[r.upperBound...])
        return rest.isEmpty ? "Day \(dayIndex + 1)" : "Day \(dayIndex + 1) · \(rest)"
    }
    @Relationship(deleteRule: .cascade, originalName: "day", inverse: \Exercise.trainingDay)
    var storedExercises: [Exercise]? = []
    var day: [Exercise] {
        get { storedExercises ?? [] }
        set { storedExercises = newValue }
    }
    var cycle: Cycles?
    var completedDate: Date?
    var canAddAccessory: Bool = true
    
    init(dayIndex: Int, dayName: String, day: [Exercise], completedDate: Date? = nil, canAddAccessory: Bool = false) {
        self.dayIndex = dayIndex
        self.dayName = dayName
        self.storedExercises = day
        self.completedDate = completedDate
        self.canAddAccessory = canAddAccessory
    }
    
    func copy() -> TrainingDay {
        let copiedExercises = day.map { $0.copy() }
        return TrainingDay(dayIndex: dayIndex, dayName: dayName, day: copiedExercises, completedDate: nil, canAddAccessory: canAddAccessory)
    }
    
    // Convenience methods for day completion
    var totalSets: Int {
        return day.reduce(0) { $0 + $1.sets.count }
    }
    
    var completedSets: Int {
        return day.reduce(0) { $0 + $1.completedSetsCount }
    }
    
    var successfulSets: Int {
        return day.reduce(0) { $0 + $1.successfulSetsCount }
    }
    
    var failedSets: Int {
        return day.reduce(0) { $0 + $1.failedSetsCount }
    }
    
    var isFullyCompleted: Bool {
        return day.allSatisfy { $0.isFullyCompleted }
    }
    
    var completionPercentage: Double {
        guard totalSets > 0 else { return 0.0 }
        return Double(completedSets) / Double(totalSets)
    }
    
    func markAsCompleted() {
        completedDate = Date()
    }
}

extension TrainingDay {
    /// The day's exercises in the order the lifter does them: their own order if they've
    /// moved any, otherwise the program's.
    var orderedExercises: [Exercise] {
        day.sorted { ($0.displayOrder ?? $0.exerciseIndex, $0.exerciseIndex) < ($1.displayOrder ?? $1.exerciseIndex, $1.exerciseIndex) }
    }

    /// Puts the exercises in this order, here and on every later day still to do that has
    /// the same exercises (the same day in later weeks), and remembers it for the program's
    /// next cycles.
    func reorder(_ ordered: [Exercise], in cycle: Cycles) {
        for (position, exercise) in ordered.enumerated() { exercise.displayOrder = position }
        let names = ordered.map(\.name)
        for other in cycle.trainingDays where other !== self && other.completedDate == nil && other.dayIndex > dayIndex {
            other.applyOrder(names)
        }
        ExerciseOrder.save(names, program: cycle.template)
    }

    /// Orders the exercises by name, if the day has exactly these exercises.
    func applyOrder(_ names: [String]) {
        guard day.map(\.name).sorted() == names.sorted() else { return }
        var remaining = day
        for (position, name) in names.enumerated() {
            guard let index = remaining.firstIndex(where: { $0.name == name }) else { continue }
            remaining.remove(at: index).displayOrder = position
        }
    }
}

/// The order the lifter likes a program's days in, so a new cycle of it starts that way.
/// Kept per program and per set of exercises, which is what makes a day that day.
enum ExerciseOrder {
    private static let storeKey = "exerciseOrders"

    private static func key(_ names: [String], program: String) -> String {
        program + "|" + names.map { $0.lowercased() }.sorted().joined(separator: "|")
    }

    static func save(_ names: [String], program: String) {
        var all = UserDefaults.standard.dictionary(forKey: storeKey) as? [String: [String]] ?? [:]
        all[key(names, program: program)] = names
        UserDefaults.standard.set(all, forKey: storeKey)
    }

    static func saved(for day: TrainingDay, program: String) -> [String]? {
        let all = UserDefaults.standard.dictionary(forKey: storeKey) as? [String: [String]] ?? [:]
        return all[key(day.day.map(\.name), program: program)]
    }

    /// A new cycle: days the lifter has reordered before start in their order.
    static func apply(to days: [TrainingDay], program: String) {
        for day in days {
            if let names = saved(for: day, program: program) { day.applyOrder(names) }
        }
    }
}
