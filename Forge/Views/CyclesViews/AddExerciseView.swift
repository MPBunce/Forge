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
    /// A hold always takes a range, in seconds, even in straight-set programs.
    let onAdd: (_ name: String, _ sets: Int, _ reps: Int, _ top: Int?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var sets = 3
    @State private var reps = 10
    @State private var low = 8
    @State private var high = 12
    @State private var rangeEdited = false
    @State private var timed = false
    @State private var timedEdited = false

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        Form {
            Section {
                TextField("Exercise name", text: $name)
                    .onChange(of: name) { suggest() }
                Stepper(value: $sets, in: 1...10) {
                    LabeledContent("Sets", value: "\(sets)")
                }
                Toggle("Timed hold", isOn: $timed)
                    .onChange(of: timed) {
                        timedEdited = true
                        rangeEdited = false
                        suggest()
                    }
                if ranges || timed {
                    RepRangeFields(low: $low, high: $high, timed: timed)
                        .onChange(of: low) { rangeEdited = true }
                        .onChange(of: high) { rangeEdited = true }
                } else {
                    Stepper(value: $reps, in: 1...50) {
                        LabeledContent("Reps", value: "\(reps)")
                    }
                }
            } footer: {
                Text(timed
                     ? "Like a plank: log seconds held, with a timer. When every hold reaches the top, add weight and start again from the bottom."
                     : ranges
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
                    if timed != TimedHold.isTimed(trimmed) { TimedHold.setTimed(trimmed, timed) }
                    if ranges || timed { onAdd(trimmed, sets, low, high) } else { onAdd(trimmed, sets, reps, nil) }
                    dismiss()
                }
                .disabled(trimmed.isEmpty)
            }
        }
    }

    /// Fills in the movement's usual range until the user picks their own.
    private func suggest() {
        // Holds by name (planks, wall sits) switch on by themselves until the user flips it.
        if !timedEdited, TimedHold.isTimed(trimmed) != timed {
            timed = TimedHold.isTimed(trimmed)
            DispatchQueue.main.async { timedEdited = false }
        }
        let range = timed ? TimedHold.defaultRange : MovementReps.range(for: trimmed)
        guard ranges || timed, !rangeEdited, let range else { return }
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
    /// Seconds for a hold, in steps of 5.
    var timed = false

    var body: some View {
        let step = timed ? 5 : 1
        Stepper(value: $low, in: step...(timed ? 595 : 49), step: step) {
            LabeledContent(timed ? "Seconds from" : "Reps from", value: timed ? TimedHold.text(low) : "\(low)")
        }
        .onChange(of: low) { if high <= low { high = low + step } }
        Stepper(value: $high, in: (2 * step)...(timed ? 600 : 50), step: step) {
            LabeledContent(timed ? "Seconds to" : "Reps to", value: timed ? TimedHold.text(high) : "\(high)")
        }
        .onChange(of: high) { if low >= high { low = high - step } }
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
                    RepRangeFields(low: $newLow, high: $newHigh, timed: TimedHold.isTimed(name))
                } footer: {
                    Text((TimedHold.isTimed(name)
                         ? "Applies to the holds you haven't done yet. When every hold reaches the top, add weight and start again from the bottom."
                         : "Applies to the sets you haven't done yet. When every set reaches the top, Forge starts you heavier next time.")
                         + " Forge remembers it for \(name) in future cycles and swaps.")
                }
                if let usual = MovementReps.usualRange(for: name) {
                    let target = usual.low, top = usual.high
                    if target != newLow || top != newHigh {
                        Section {
                            Button("Use the usual \(TimedHold.isTimed(name) ? TimedHold.rangeText(target, top) : "\(target)–\(top)") for this movement") {
                                newLow = target
                                newHigh = top
                            }
                        }
                    }
                }
            }
            .navigationTitle(TimedHold.isTimed(name) ? "Hold Time" : "Rep Range")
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
