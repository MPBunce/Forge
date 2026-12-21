//
//  ExerciseRowView.swift
//  Forge
//

import SwiftUI
import SwiftData

extension CyclesDetailView {
    // MARK: - Exercise Row View
    struct ExerciseRowView: View {
        let exercise: Exercise
        @Environment(\.weightUnit) private var unit
        @Environment(\.showsRepRanges) private var showsRepRanges
        
        var body: some View {
            VStack(alignment: .leading, spacing: 8) {
                // Exercise header with name and completion status
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.name)
                            .font(.headline)
                            .foregroundColor(.primary)
                    }
                    
                    Spacer()
                    
                    // Completion indicator
                    if !exercise.sets.isEmpty {
                        let completedSets = exercise.sets.filter { $0.isCompleted }.count
                        let totalSets = exercise.sets.count
                        
                        HStack(spacing: 4) {
                            Text("\(completedSets)/\(totalSets)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Image(systemName: completedSets == totalSets ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(completedSets == totalSets ? .green : .secondary)
                                .font(.caption)
                        }
                    }
                }
                
                // Preview of the first few sets, in set order
                if !exercise.sets.isEmpty {
                    let orderedSets = exercise.orderedSets
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(orderedSets.prefix(3).enumerated()), id: \.offset) { index, set in
                            HStack(spacing: 8) {
                                Text("Set \(index + 1)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .frame(width: 40, alignment: .leading)
                                
                                Text(CyclesDetailView.setSummary(set, unit: unit, ranges: showsRepRanges))
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundColor(set.reps == nil && set.weight == nil ? .secondary : .primary)
                                
                                Spacer()
                                
                                if set.isCompleted {
                                    Image(systemName: set.wasSuccessful ? "checkmark.circle.fill" : "xmark.circle.fill")
                                        .foregroundColor(set.wasSuccessful ? .green : .red)
                                        .font(.caption)
                                }
                            }
                        }
                        
                        if orderedSets.count > 3 {
                            Text("+ \(orderedSets.count - 3) more")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.leading, 8)
                }
            }
            .padding(.vertical, 4)
        }
    }
    // MARK: - Helper Methods
    private static func setSummary(_ set: ExerciseSet, unit: String, ranges: Bool) -> String {
        let timed = TimedHold.isTimed(set.exercise?.name ?? "")
        let reps: String? = timed
            ? (set.isAmrap && set.amrapTargetReps != nil && (ranges || set.completionStatus == .notStarted)
               ? TimedHold.rangeText(of: set) : set.reps.map(TimedHold.text))
            : ranges && set.isAmrap && set.amrapTargetReps != nil
            ? "\(Progression.rangeText(of: set)) reps"
            : set.reps.map { "\($0)\(set.isAmrap ? "+" : "") reps" }
        let isBodyweight = Bodyweight.isBodyweight(set.exercise?.name ?? "")
        let weight: String? = isBodyweight
            ? set.weight.flatMap { $0 > 0 ? "BW+\(WeightConverter.format($0)) \(unit)" : nil }
            : set.weight.map { $0 == 0 ? "BW" : "\(WeightConverter.format($0)) \(unit)" }
        switch (reps, weight) {
        case let (r?, w?): return "\(r) @ \(w)"
        case let (r?, nil): return r
        case let (nil, w?): return w
        default: return "Not set"
        }
    }
}
