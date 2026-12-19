//
//  SetRowView.swift
//  Forge
//

import SwiftUI
import Foundation
import SwiftData

// MARK: - Modern Set Row Component
struct ModernSetRowView: View {
    @Environment(\.restSeconds) private var restSeconds
    let set: ExerciseSet
    let number: Int
    var isPB = false
    let canDelete: Bool
    let onDelete: () -> Void
    let onEdit: () -> Void
    
    var body: some View {
        HStack(spacing: 10) {
            SetStatusButton(set: set)
            
            Text("\(number)")
                .font(.caption)
                .foregroundColor(.secondary)
                .monospacedDigit()
                .frame(width: 16)
            
            // Tap the numbers to change them.
            if set.isEditable || set.isAmrap {
                Button(action: onEdit) {
                    HStack(spacing: 6) {
                        SetDisplayValues(set: set)
                        Image(systemName: "pencil")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 6)
                    .padding(.horizontal, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color(.tertiarySystemFill)))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Edit weight and reps")
            } else {
                SetDisplayValues(set: set)
            }

            if isPB {
                HStack(spacing: 2) {
                    Image(systemName: "trophy.fill")
                    Text("PB")
                }
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(.yellow))
                    .fixedSize()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Personal best")
            }

            Spacer(minLength: 0)
            
            SetActionsMenu(
                set: set,
                canDelete: canDelete,
                canEdit: set.isEditable || set.isAmrap,
                onDelete: onDelete,
                onEdit: onEdit,
                onReset: { withAnimation(.spring(response: 0.3)) { set.reset() } }
            )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(set.isCompleted ? Color.gray.opacity(0.05) : Color.clear)
        .overlay(
            Rectangle()
                .frame(height: 0.5)
                .foregroundColor(Color(.separator)),
            alignment: .bottom
        )
        .contentShape(Rectangle())
        .onTapGesture {
            // AMRAP sets are logged by entering reps, so tapping the row opens that sheet instead.
            if set.isAmrap {
                onEdit()
            } else {
                withAnimation(.spring(response: 0.3)) { set.cycleStatus() }
                if set.completionStatus == .completedSuccessfully {
                    RestTimer.shared.startIfEnabled(seconds: restSeconds)
                }
            }
        }
    }
}

// MARK: - Set Status Button Component
struct SetStatusButton: View {
    let set: ExerciseSet
    
    private var statusColor: Color {
        switch set.completionStatus {
        case .notStarted: return .secondary
        case .completedSuccessfully: return .green
        case .failed: return .red
        }
    }
    
    private var statusIcon: String {
        if set.isAmrap && set.completionStatus == .notStarted {
            return "circle.dashed"
        }
        
        switch set.completionStatus {
        case .notStarted: return "circle"
        case .completedSuccessfully: return "checkmark.circle.fill"
        case .failed: return "xmark.circle.fill"
        }
    }
    
    var body: some View {
        Image(systemName: statusIcon)
            .font(.title2)
            .foregroundColor(statusColor)
            .accessibilityLabel(set.completionStatus == .notStarted ? "Not done" : set.wasSuccessful ? "Done" : "Failed")
    }
}

// MARK: - Set Display Values Component
struct SetDisplayValues: View {
    let set: ExerciseSet
    @Environment(\.isBodyweight) private var isBodyweight
    @Environment(\.showsRepRanges) private var showsRepRanges
    @Environment(\.isTimed) private var isTimed
    @Environment(\.weightUnit) private var unit

    /// Small gray unit after a number, like the "lbs" in "135 lbs".
    private func unitLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundColor(.secondary)
    }

    /// "135 lbs", "BW", "BW+25 lbs", or "Add weight" when an editable set has none yet.
    @ViewBuilder private var weight: some View {
        if isBodyweight || set.weight == 0 {
            Text(Bodyweight.text(set.weight, isBodyweight: isBodyweight))
                .fontWeight(.medium)
            if let added = set.weight, added > 0 { unitLabel(unit) }
        } else if let weight = set.weight {
            Text(WeightConverter.format(weight))
                .fontWeight(.medium)
            unitLabel(unit)
        } else {
            Text(set.isEditable ? "Add weight" : "—")
                .foregroundColor(.secondary)
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                weight

                Text("×")
                    .foregroundColor(.secondary)

                Text(set.reps.map { isTimed ? TimedHold.text($0) : "\($0)" } ?? "—")
                    .fontWeight(.medium)
                    .foregroundColor(set.reps != nil ? .primary : .secondary)
                // Holds already read as time ("30s"), so only reps get a unit.
                if !isTimed { unitLabel(set.reps == 1 ? "rep" : "reps") }
            }
            .font(.body)
            .monospacedDigit()
            // Never wrap "205" onto two lines when the row is busy.
            .fixedSize()

            if set.isAmrap {
                Text(isTimed ? (set.amrapTargetReps == nil ? "Hold" : TimedHold.rangeText(of: set))
                     : set.amrapTargetReps.map { showsRepRanges ? Progression.rangeText(of: set) : "AMRAP \($0)+" } ?? "AMRAP")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundColor(.orange)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.orange.opacity(0.15))
                    .cornerRadius(4)
            }
        }
    }
}

// MARK: - Set Actions Menu Component
struct SetActionsMenu: View {
    let set: ExerciseSet
    let canDelete: Bool
    let canEdit: Bool
    let onDelete: () -> Void
    let onEdit: () -> Void
    let onReset: () -> Void
    
    var body: some View {
        Menu {
            if canEdit {
                Button(set.isAmrap ? "Log Reps" : "Edit", action: onEdit)
            }
            
            if set.isCompleted {
                Button("Reset", action: onReset)
            }
            
            if canDelete {
                Button("Delete", role: .destructive, action: onDelete)
            }
        } label: {
            Image(systemName: "ellipsis")
                .foregroundColor(.secondary)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .disabled(!canEdit && !canDelete && !set.isCompleted)
    }
}
