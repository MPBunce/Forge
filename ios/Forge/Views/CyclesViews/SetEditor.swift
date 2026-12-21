//
//  SetEditor.swift
//  Forge
//

import SwiftUI
import Foundation
import SwiftData

private struct SetEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.weightUnit) private var unit
    @Environment(\.weightStep) private var step
    @Environment(\.weightStart) private var start
    @Environment(\.lastWeight) private var lastWeight
    @Environment(\.isBodyweight) private var isBodyweight
    @Environment(\.isTimed) private var isTimed
    @Environment(\.barWeight) private var bar
    @Environment(\.smallestPlate) private var smallestPlate
    @AppStorage(PreferenceKeys.showPlates) private var showPlates = true
    private var plus = ForgePlus.shared

    let title: String
    let confirmTitle: String
    var weightEditable = true
    var repsEditable = true
    var repsLabel = "Reps"
    var targetReps: Int? = nil
    /// The top of a hold's range, for the timer's second buzz.
    var rangeTop: Int? = nil
    var note: String? = nil
    @State var weight: Double?
    @State var reps: Int?
    let onSave: (Double?, Int?) -> Void
    var onCancel: (() -> Void)? = nil

    @State private var weightText = ""
    @State private var repsText = ""
    @FocusState private var focused: Field?
    enum Field { case weight, reps }

    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                if let note {
                    Label(note, systemImage: "lock.fill")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                stepperRow(label: isBodyweight ? "Added weight (\(unit))" : "Weight (\(unit))",
                           text: $weightText, field: .weight, editable: weightEditable,
                           keyboard: .decimalPad, placeholder: isBodyweight ? "BW" : "—",
                           minus: { adjustWeight(-step) }, plus: { adjustWeight(step) })
                if isBodyweight, weightEditable {
                    Text(weightText.isEmpty ? (isTimed ? "Bodyweight. Tap + to add a plate or vest." : "Bodyweight. Tap + to add weight with a belt or dumbbell.")
                                            : "Bodyweight plus \(weightText) \(unit).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else if Double(weightText) == 0, weightEditable {
                    Text("0 logs as bodyweight (BW).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else if plus.isActive, weightEditable {
                    platesRow
                }
                stepperRow(label: isTimed ? "Seconds" : repsLabel, text: $repsText, field: .reps, editable: repsEditable,
                           keyboard: .numberPad,
                           minus: { adjustReps(isTimed ? -5 : -1) }, plus: { adjustReps(isTimed ? 5 : 1) })
                if isTimed, repsEditable {
                    HoldTimer(seconds: $repsText, target: targetReps, top: rangeTop)
                }
                if let target = targetReps {
                    let done = Int(repsText)
                    Label(done == nil ? (isTimed ? "Target \(TimedHold.text(target))+" : "Target \(target)+ reps")
                                      : (done! >= target ? "Target reached" : "Below the \(isTimed ? TimedHold.text(target) : "\(target)")+ target"),
                          systemImage: done == nil ? "target" : (done! >= target ? "checkmark.circle.fill" : "xmark.circle.fill"))
                        .font(.subheadline)
                        .foregroundStyle(done == nil ? Color.secondary : (done! >= target ? Color.green : Color.red))
                }
                Spacer(minLength: 0)
                Button {
                    save()
                } label: {
                    Text(confirmTitle)
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .disabled(!isValid)
            }
            .padding(20)
            .navigationTitle(isTimed && title == "As Many Reps As Possible" ? "Hold" : title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onCancel?() ?? dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focused = nil }.fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.height((targetReps == nil ? 340 : 380) + (isTimed && repsEditable ? 70 : 0)), .large])
        .presentationDragIndicator(.visible)
        .onAppear {
            // A set with no weight yet starts on the weight last used for this lift.
            if weight == nil, weightEditable, let lastWeight { weight = lastWeight }
            // Bodyweight with nothing added shows as "BW" (the empty field), not 0.
            if isBodyweight, weight == 0 { weight = nil }
            weightText = weight.map { WeightConverter.format($0) } ?? ""
            repsText = reps.map(String.init) ?? ""
        }
        .onChange(of: focused) { _, field in
            // Select the number so typing replaces it instead of adding digits in front.
            guard field != nil else { return }
            DispatchQueue.main.async {
                UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil)
            }
        }
    }

    /// Forge Plus: what to load on each side of the bar. Tap to hide or show it.
    @ViewBuilder
    private var platesRow: some View {
        if let weight = Double(weightText),
           let result = PlateCalculator.plates(for: weight, bar: bar, smallest: smallestPlate, kilograms: unit == "kg") {
            Button {
                showPlates.toggle()
            } label: {
                Label(showPlates
                      ? "Per side: \(PlateCalculator.describe(result.plates))\(result.remainder > 0 ? " (+\(WeightConverter.format(result.remainder)) short)" : "")"
                      : "Show plates",
                      systemImage: "circle.grid.cross")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows or hides the plates for each side of the bar")
        }
    }

    private var isValid: Bool {
        (weightText.isEmpty || Double(weightText) != nil) && (repsText.isEmpty || Int(repsText) != nil)
            && (targetReps == nil || Int(repsText) != nil)
    }

    private func save() {
        // A bodyweight set with nothing added saves as 0: done, at bodyweight.
        let weight = Double(weightText) ?? (isBodyweight && weightEditable ? 0 : nil)
        onSave(weight, Int(repsText))
        if onCancel == nil { dismiss() }
    }

    private func adjustWeight(_ delta: Double) {
        // A blank weight jumps straight to a sensible starting point instead of 0.
        guard let current = Double(weightText) else {
            // Bodyweight: + adds the first step; − stays at bodyweight.
            if isBodyweight {
                if delta > 0 { weightText = WeightConverter.format(step) }
                return
            }
            weightText = WeightConverter.format(start)
            return
        }
        let next = max(0, ((current + delta) * 100).rounded() / 100)
        weightText = isBodyweight && next == 0 ? "" : WeightConverter.format(next)
    }

    private func adjustReps(_ delta: Int) {
        repsText = String(max(0, (Int(repsText) ?? 0) + delta))
    }

    private func stepperRow(label: String, text: Binding<String>, field: Field, editable: Bool,
                            keyboard: UIKeyboardType, placeholder: String = "—",
                            minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        VStack(spacing: 6) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 16) {
                roundButton("minus", action: minus).disabled(!editable)
                TextField(placeholder, text: text)
                    .font(.system(size: 40, weight: .semibold, design: .rounded).monospacedDigit())
                    .multilineTextAlignment(.center)
                    .keyboardType(keyboard)
                    .focused($focused, equals: field)
                    .disabled(!editable)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(label)
                roundButton("plus", action: plus).disabled(!editable)
            }
        }
        .opacity(editable ? 1 : 0.5)
    }

    private func roundButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title2.weight(.semibold))
                .frame(width: 56, height: 56)
                .background(Circle().fill(Color(.tertiarySystemFill)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(symbol == "plus" ? "Increase" : "Decrease")
    }
}

// MARK: - Add Set View
struct AddSetView: View {
    let onAdd: (Double?, Int?) -> Void

    var body: some View {
        SetEditor(title: "Add Set", confirmTitle: "Add Set", weight: nil, reps: nil, onSave: onAdd)
    }
}

// MARK: - Regular Set Edit View
struct EditRegularSetView: View {
    let initialWeight: Double?
    let initialReps: Int?
    let isEditable: Bool
    let onSave: (Double?, Int?) -> Void
    let onCancel: () -> Void

    init(initialWeight: Double?, initialReps: Int?, isEditable: Bool, onSave: @escaping (Double?, Int?) -> Void, onCancel: @escaping () -> Void) {
        self.initialWeight = initialWeight
        self.initialReps = initialReps
        self.isEditable = isEditable
        self.onSave = onSave
        self.onCancel = onCancel
    }

    var body: some View {
        SetEditor(title: "Edit Set", confirmTitle: "Save",
                  weightEditable: isEditable, repsEditable: isEditable,
                  note: isEditable ? nil : "Set by the program",
                  weight: initialWeight, reps: initialReps,
                  onSave: onSave, onCancel: onCancel)
    }
}

// MARK: - Edit Set Sheet View
struct EditSetSheetView: View {
    let set: ExerciseSet
    let onUpdateAmrap: (Int?, Double?) -> Void
    let onUpdateRegular: (Double?, Int?) -> Void
    let onCancel: () -> Void
    
    var body: some View {
        if set.isAmrap {
            EditAmrapSetView(
                initialReps: set.reps,
                weight: set.weight,
                isWeightEditable: set.isEditable,
                targetReps: set.amrapTargetReps,
                rangeTop: set.amrapTargetReps == nil ? nil : Progression.top(of: set),
                onSave: onUpdateAmrap,
                onCancel: onCancel
            )
        } else {
            EditRegularSetView(
                initialWeight: set.weight,
                initialReps: set.reps,
                isEditable: set.isEditable,
                onSave: onUpdateRegular,
                onCancel: onCancel
            )
        }
    }
}

// MARK: - AMRAP Set Edit View
struct EditAmrapSetView: View {
    let initialReps: Int?
    let weight: Double?
    let isWeightEditable: Bool
    let targetReps: Int?
    var rangeTop: Int? = nil
    let onSave: (Int?, Double?) -> Void
    let onCancel: () -> Void

    init(initialReps: Int?, weight: Double?, isWeightEditable: Bool, targetReps: Int?, rangeTop: Int? = nil, onSave: @escaping (Int?, Double?) -> Void, onCancel: @escaping () -> Void) {
        self.initialReps = initialReps
        self.weight = weight
        self.isWeightEditable = isWeightEditable
        self.targetReps = targetReps
        self.rangeTop = rangeTop
        self.onSave = onSave
        self.onCancel = onCancel
    }

    var body: some View {
        SetEditor(title: "As Many Reps As Possible", confirmTitle: "Save",
                  weightEditable: isWeightEditable, repsLabel: "Reps done", targetReps: targetReps, rangeTop: rangeTop,
                  weight: weight, reps: initialReps ?? targetReps,
                  onSave: { w, r in onSave(r, isWeightEditable ? w : weight) }, onCancel: onCancel)
    }
}
