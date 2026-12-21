//
//  ProgramStartView.swift
//  Forge
//
//  Shown after picking a built-in program: what's in it, and (Forge Plus) swapping
//  any lift for a variation before the cycle starts.
//

import SwiftUI

struct ProgramStartView: View {
    let template: Template
    let settings: UserSettings
    /// Called with the chosen swaps, each for one day of the program.
    let onStart: ([ExerciseSwaps.Slot: String]) -> Void

    @State private var swaps: [ExerciseSwaps.Slot: String] = [:]
    @State private var showingPlus = false
    @State private var alsoStartRuns = true
    @Environment(\.modelContext) private var context
    private var plus = ForgePlus.shared

    init(template: Template, settings: UserSettings, previousSwaps: [ExerciseSwaps.Slot: String] = [:],
         onStart: @escaping ([ExerciseSwaps.Slot: String]) -> Void) {
        self.template = template
        self.settings = settings
        self.onStart = onStart
        _swaps = State(initialValue: previousSwaps)
    }

    /// The program's days and their lifts. A swap changes that day only (and the same day in later weeks).
    private var days: [(position: Int, name: String, lifts: [String])] {
        ExerciseSwaps.days(in: template.programType.createProgram(with: settings).generateDays(with: settings))
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label(template.programType.frequency, systemImage: "calendar")
                        .font(.subheadline.weight(.semibold))
                    Text(template.programType.about)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
            }

            ForEach(Array(days.enumerated()), id: \.element.position) { i, day in
                Section {
                    ForEach(day.lifts, id: \.self) { lift in
                        let slot = ExerciseSwaps.Slot(day: day.position, lift: lift)
                        if plus.isActive {
                            NavigationLink {
                                ExerciseSwapPicker(lift: lift, choice: binding(for: slot))
                            } label: {
                                liftRow(slot)
                            }
                        } else {
                            liftRow(slot)
                        }
                    }
                } header: {
                    Text(day.name)
                } footer: {
                    if plus.isActive && i == days.count - 1 {
                        Text(swaps.isEmpty
                             ? "Tap a lift to swap it for a variation on that day. Sets, reps and weights stay as the program sets them."
                             : "Sets, reps and weights stay as the program sets them, so check the weights on swapped lifts.")
                    }
                }
            }

            if template.programType == .hybridUpperLower {
                Section {
                    Toggle("Also start Hybrid Runs", isOn: $alsoStartRuns)
                } footer: {
                    Text("Adds the matching running plan to Training › Running: an easy run Tuesday, a tempo run Thursday and a long run Saturday.")
                }
            }

            if !plus.isActive {
                Section {
                    Button {
                        showingPlus = true
                    } label: {
                        HStack {
                            Label("Swap exercises", systemImage: "lock")
                            Spacer()
                            PlusBadge()
                        }
                    }
                } footer: {
                    Text("With Forge Plus, swap any lift for a variation, like Squat for Front Squat.")
                }
            }
        }
        .navigationTitle(template.name)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button {
                if template.programType == .hybridUpperLower && alsoStartRuns {
                    context.insert(RunPlanTemplate.hybridRuns.createPlan())
                }
                onStart(swaps)
            } label: {
                Text("Start Cycle")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
        .navigationDestination(isPresented: $showingPlus) {
            ForgePlusView()
        }
    }

    private func liftRow(_ slot: ExerciseSwaps.Slot) -> some View {
        let lift = slot.lift
        return VStack(alignment: .leading, spacing: 2) {
            Text(swaps[slot] ?? lift)
            if let swapped = swaps[slot] {
                Text("Instead of \(lift)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(swapped), instead of \(lift)")
            }
        }
    }

    private func binding(for slot: ExerciseSwaps.Slot) -> Binding<String> {
        Binding(
            get: { swaps[slot] ?? slot.lift },
            set: { swaps[slot] = $0 == slot.lift ? nil : $0 }
        )
    }
}

/// Pick a variation for one lift: keep it, choose a suggestion, or type any exercise.
struct ExerciseSwapPicker: View {
    let lift: String
    @Binding var choice: String
    var note: String? = nil
    /// Mid-cycle, the program's own lift for this slot when it's been swapped, so it can be picked again.
    var programLift: String? = nil

    private var original: String { programLift ?? lift }
    @Environment(\.dismiss) private var dismiss
    @State private var custom = ""

    var body: some View {
        List {
            Section {
                row(original, detail: "As written in the program")
                if original != lift { row(lift, detail: "Now") }
            } footer: {
                if let note { Text(note) }
            }

            let options = ExerciseSwaps.alternatives(for: lift)
                .filter { PersonalBests.key($0) != PersonalBests.key(original) }
            if !options.isEmpty {
                Section("Variations") {
                    ForEach(options, id: \.self) { row($0) }
                }
            }

            Section {
                HStack {
                    TextField("Another exercise", text: $custom)
                        .submitLabel(.done)
                        .onSubmit(useCustom)
                    Button("Use", action: useCustom)
                        .disabled(custom.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } header: {
                Text("Custom")
            }
        }
        .navigationTitle("Swap \(lift)")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            let isOffered = choice == lift || choice == original || ExerciseSwaps.alternatives(for: lift).contains(choice)
            if !isOffered { custom = choice }
        }
    }

    private func row(_ name: String, detail: String? = nil) -> some View {
        Button {
            choice = name
            dismiss()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).foregroundStyle(.primary)
                    if let detail {
                        Text(detail).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if choice == name {
                    Image(systemName: "checkmark").foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func useCustom() {
        let name = custom.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        choice = name
        dismiss()
    }
}
