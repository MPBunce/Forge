//
//  AddExerciseView.swift
//  Forge
//

import SwiftUI
import SwiftData

/// Forge Plus: add an exercise to one training day of a running cycle. In rep-range
/// programs it takes a range, suggested from the exercise's name until you change it.
struct AddExerciseView: View {
    var ranges = false
    let onAdd: (_ name: String, _ sets: Int, _ reps: Int, _ top: Int?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var sets = 3
    @State private var reps = 10
    @State private var low = 8
    @State private var high = 12
    @State private var rangeEdited = false

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        Form {
            Section {
                TextField("Exercise name", text: $name)
                    .onChange(of: name) { suggest() }
                Stepper(value: $sets, in: 1...10) {
                    LabeledContent("Sets", value: "\(sets)")
                }
                if ranges {
                    RepRangeFields(low: $low, high: $high)
                        .onChange(of: low) { rangeEdited = true }
                        .onChange(of: high) { rangeEdited = true }
                } else {
                    Stepper(value: $reps, in: 1...50) {
                        LabeledContent("Reps", value: "\(reps)")
                    }
                }
            } footer: {
                Text(ranges
                     ? "When every set reaches the top of the range, Forge starts you heavier next time. Enter the weight when you log each set."
                     : "Enter the weight on each set when you log it.")
            }
        }
        .navigationTitle("Add Exercise")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Add") {
                    if ranges { onAdd(trimmed, sets, low, high) } else { onAdd(trimmed, sets, reps, nil) }
                    dismiss()
                }
                .disabled(trimmed.isEmpty)
            }
        }
    }

    /// Fills in the movement's usual range until the user picks their own.
    private func suggest() {
        guard ranges, !rangeEdited, let range = MovementReps.range(for: trimmed) else { return }
        low = range.low
        high = range.high
        // Setting these fired onChange; this was a suggestion, not the user's choice.
        DispatchQueue.main.async { rangeEdited = false }
    }
}

/// "From" and "To" steppers for a rep range, keeping To above From.
struct RepRangeFields: View {
    @Binding var low: Int
    @Binding var high: Int

    var body: some View {
        Stepper(value: $low, in: 1...49) {
            LabeledContent("Reps from", value: "\(low)")
        }
        .onChange(of: low) { if high <= low { high = low + 1 } }
        Stepper(value: $high, in: 2...50) {
            LabeledContent("Reps to", value: "\(high)")
        }
        .onChange(of: high) { if low >= high { low = high - 1 } }
    }
}

/// Change an exercise's rep range; applies to the sets not yet done.
struct RepRangeEditor: View {
    let name: String
    let low: Int
    let high: Int
    let onSave: (Int, Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var newLow = 8
    @State private var newHigh = 12

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    RepRangeFields(low: $newLow, high: $newHigh)
                } footer: {
                    Text("Applies to the sets you haven't done yet. When every set reaches the top, Forge starts you heavier next time.")
                }
                if let usual = MovementReps.range(for: name) {
                    let target = usual.low, top = usual.high
                    if target != newLow || top != newHigh {
                        Section {
                            Button("Use the usual \(target)–\(top) for this movement") {
                                newLow = target
                                newHigh = top
                            }
                        }
                    }
                }
            }
            .navigationTitle("Rep Range")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(newLow, newHigh)
                        dismiss()
                    }
                }
            }
            .onAppear {
                newLow = low
                newHigh = high
            }
        }
        .presentationDetents([.medium])
    }
}
