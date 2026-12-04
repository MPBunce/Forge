//
//  ExerciseDetailView+Actions.swift
//  Forge
//

import SwiftUI
import SwiftData

extension ExerciseDetailView {
    var isBodyweight: Bool { Bodyweight.isBodyweight(exercise?.name ?? "") }
    /// The range of the next set to do, in rep-range programs; nil once every set is done.
    func rangeSummary(_ sets: [ExerciseSet]) -> (low: Int, high: Int)? {
        guard progressionMode == .ranges,
              let next = sets.first(where: { $0.completionStatus == .notStarted }) else { return nil }
        if next.isAmrap, let target = next.amrapTargetReps { return (target, Progression.top(of: next)) }
        // Straight sets in a range program: offer the movement's usual range to start from.
        if let usual = MovementReps.range(for: exercise?.name ?? "") { return usual }
        let target = next.reps ?? 8
        return (target, Progression.top(forTarget: target))
    }
    private var usesRepRanges: Bool { Progression.usesRepRanges(cycle) }
    var progressionMode: Progression.Mode? { Progression.mode(for: exercise, in: cycle) }
    /// Progression news: going up today, or earned it with today's sets.
    func progressionLine(_ sets: [ExerciseSet]) -> String? {
        guard let mode = progressionMode else { return nil }
        if Progression.earnedIncrease(sets, mode: mode) {
            return mode == .ranges ? "Top of the range on every set. Go up next time."
                                   : "Every set done. Go up next time."
        }
        if let from = movedUpFrom, !sets.contains(where: { $0.completionStatus != .notStarted }) {
            return isBodyweight
                ? "You hit the top of the range last time, so add a little weight today."
                : "Up from \(WeightConverter.format(from)) \(cycle.weightUnit): you got every rep last time."
        }
        return nil
    }
    /// Plus: ramp-up sets before the working weight, on the day's main lifts.
    func warmUp(_ sets: [ExerciseSet]) -> [WarmUp.Step]? {
        guard let exercise, !isBodyweight, exercise.exerciseIndex <= 1 else { return nil }
        let working = sets.compactMap(\.weight).max() ?? currentLastWeight ?? 0
        guard working > 0 else { return nil }
        return WarmUp.steps(to: working, bar: bar, smallest: smallestPlate, isBarbell: WarmUp.isBarbell(exercise.name))
    }
    /// The last weight logged for this lift: earlier in today's sets, or in an earlier session.
    var currentLastWeight: Double? {
        let doneToday = (exercise?.orderedSets ?? []).filter { $0.completionStatus != .notStarted }
        return doneToday.compactMap(\.weight).last ?? lastWeight
    }
    /// The set in this session that beats the lift's previous best, if one does.
    func pbSet(in sets: [ExerciseSet]) -> ExerciseSet? {
        PersonalBests.newBest(among: sets, usesKilograms: cycle.usesKilograms, previous: previousBest)
    }
    /// A pair of the smallest plates, in the cycle's unit. Read once when the screen opens.
    func loadWeightStep() {
        let settings = (try? context.fetch(FetchDescriptor<Settings>()))?.first
        let plate = cycle.usesKilograms ? (settings?.smallestPlateKg ?? 1.25) : (settings?.smallestPlateLbs ?? 2.5)
        weightStep = plate * 2
        smallestPlate = plate
        RestTimer.migrateDefault(settings)
        restSeconds = settings?.defaultRestTime ?? RestTimer.defaultSeconds
        let bar = cycle.usesKilograms ? (settings?.barbellKg ?? 20) : (settings?.barbellLbs ?? 45)
        self.bar = bar
        lastTime = findLastSession()
        if let exercise {
            let all = (try? context.fetch(FetchDescriptor<Cycles>())) ?? []
            previousBest = PersonalBests.best(for: exercise.name, in: all,
                                              excluding: Set(exercise.sets.map(\.persistentModelID)))
            note = ExerciseNotes.note(for: exercise.name)
            if let last = LastWeight.lastSession(for: exercise, in: all, usesKilograms: cycle.usesKilograms) {
                lastWeight = last.weight
                // Double progression: every set at the top of its range last time, so go up a step.
                // Judged by the rules of the cycle that session was in, so a 5/3/1 AMRAP
                // never counts as topping out a rep range.
                if progressionMode != nil,
                   let lastMode = Progression.mode(for: last.sets.first?.exercise, in: last.cycle),
                   Progression.earnedIncrease(last.sets, mode: lastMode) {
                    movedUpFrom = last.weight
                    lastWeight = last.weight + weightStep
                }
            }
        }
        // Bodyweight lifts start at no added weight, not an empty bar.
        weightStart = currentLastWeight ?? exercise?.orderedSets.compactMap(\.weight).last ?? lastTime?.topWeight
            ?? (isBodyweight ? 0 : bar)
    }
    /// The most recent earlier time this exercise was logged: earlier days in this cycle,
    /// then earlier cycles in the same unit, so a new cycle picks up where the last one left off.
    private func findLastSession() -> LastSession? {
        guard let name = exercise?.name else { return nil }
        let logged: (Exercise) -> [ExerciseSet] = { $0.orderedSets.filter { $0.weight != nil && $0.reps != nil } }

        let earlierDays = cycle.trainingDays
            .filter { $0.dayIndex < dayIndex }
            .sorted { $0.dayIndex > $1.dayIndex }
        for day in earlierDays {
            if let match = day.day.first(where: { $0.name == name }), !logged(match).isEmpty {
                return LastSession(sets: logged(match), when: day.completedDate.map(Self.short) ?? day.displayName)
            }
        }

        let start = cycle.startDate
        let descriptor = FetchDescriptor<Cycles>(
            predicate: #Predicate { $0.startDate < start },
            sortBy: [SortDescriptor(\.startDate, order: .reverse)]
        )
        let earlier = (try? context.fetch(descriptor)) ?? []
        for past in earlier where past.usesKilograms == cycle.usesKilograms {
            for day in past.trainingDays.sorted(by: { $0.dayIndex > $1.dayIndex }) {
                if let match = day.day.first(where: { $0.name == name }), !logged(match).isEmpty {
                    return LastSession(sets: logged(match), when: Self.short(day.completedDate ?? past.startDate))
                }
            }
        }
        return nil
    }
    private static func short(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day())
    }
    func addSet(weight: Double?, reps: Int?) {
        guard let exercise, exercise.canAlterSets else { return }

        let nextIndex = (exercise.sets.map { $0.setIndex }.max() ?? -1) + 1
        let newSet = ExerciseSet(
            setIndex: nextIndex,
            weight: weight,
            reps: reps,
            isEditable: true,
            completionStatus: .notStarted
        )
        withAnimation(.spring()) {
            exercise.sets.append(newSet)
        }
    }
    func deleteSet(_ set: ExerciseSet) {
        guard let exercise, exercise.canAlterSets else { return }

        withAnimation(.spring()) {
            exercise.sets.removeAll { $0 === set }
            context.delete(set)
            for (i, remaining) in exercise.orderedSets.enumerated() {
                remaining.setIndex = i
            }
        }
    }
    func updateAmrapSet(_ set: ExerciseSet, reps: Int?, weight: Double?) {
        set.reps = reps
        set.weight = weight
        // Hitting the target counts as a success; falling short is a fail.
        if let reps {
            if let target = set.amrapTargetReps, reps < target {
                set.completionStatus = .failed
            } else {
                set.completionStatus = .completedSuccessfully
            }
            RestTimer.shared.startIfEnabled(seconds: restSeconds)
        } else {
            set.completionStatus = .notStarted
        }
        editingSet = nil
    }
}
