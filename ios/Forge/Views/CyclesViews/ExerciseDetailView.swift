//
//  ExerciseDetailView.swift
//  Forge
//
//  Created by Matthew Bunce on 2025-06-10.
//

import SwiftUI
import SwiftData

/// What was lifted the last time this exercise came up, to aim to beat it.
struct LastSession {
    let sets: [ExerciseSet]
    let when: String

    var topWeight: Double? { sets.compactMap(\.weight).max() }
}

// MARK: - Main Exercise Detail View
// Changes are written straight to the model as they happen, like the set status taps,
// so there is no separate Save step that could be skipped or half-applied.
struct ExerciseDetailView: View {
    let cycle: Cycles
    let dayIndex: Int
    let exerciseIndex: Int

    @Environment(\.modelContext) var context
    @State var weightStep: Double = 5
    @State var weightStart: Double = 45
    @State var restSeconds = RestTimer.defaultSeconds
    @State var bar: Double = 45
    @State var smallestPlate: Double = 2.5
    @State private var showingAddSetSheet = false
    @State var editingSet: ExerciseSet? = nil
    @State var lastTime: LastSession? = nil
    /// The weight last logged for this lift, anywhere.
    @State var lastWeight: Double?
    /// Last time every set reached the top of its range, so the weight has gone up.
    @State var movedUpFrom: Double?
    @State var note: String?
    @State private var editingNote = false
    @State private var editingRange = false
    @State private var showingPlus = false
    /// Bumped when the exercise is switched to or from a hold, to redraw.
    @State private var holdChanges = 0
    private var isTimed: Bool { _ = holdChanges; return TimedHold.isTimed(exercise?.name ?? "") }
    private var plus = ForgePlus.shared
    /// The best this lift had been before today's sets, to spot a new PB.
    @State var previousBest: PersonalBests.Best?

    var exercise: Exercise? {
        cycle.trainingDays
            .first(where: { $0.dayIndex == dayIndex })?
            .day.first(where: { $0.exerciseIndex == exerciseIndex })
    }

    var body: some View {
        let sets = exercise?.orderedSets ?? []
        let canAlterSets = exercise?.canAlterSets ?? false

        ScrollView {
            LazyVStack(spacing: 0) {
                if let note {
                    Button { editingNote = true } label: {
                        Label(note, systemImage: "note.text")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .multilineTextAlignment(.leading)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal)
                    .padding(.bottom, 6)
                }
                if let range = rangeSummary(sets) {
                    Button { editingRange = true } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.left.and.right")
                            Text(isTimed ? TimedHold.rangeText(range.low, range.high) : "\(range.low)–\(range.high) reps")
                            Text("Edit").foregroundStyle(.tint)
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isTimed ? "Hold \(range.low) to \(range.high) seconds. Edit" : "Rep range \(range.low) to \(range.high). Edit")
                    .padding(.horizontal)
                    .padding(.bottom, 6)
                }
                if let line = progressionLine(sets) {
                    Label(line, systemImage: "arrow.up.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.green)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                        .padding(.bottom, 6)
                }
                if plus.isActive, let steps = warmUp(sets), !steps.isEmpty {
                    Text("Warm-up  " + steps.map { "\(WeightConverter.format($0.weight))×\($0.reps)" }.joined(separator: " · "))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                        .padding(.bottom, 4)
                        .accessibilityLabel("Warm-up sets: " + steps.map { "\(WeightConverter.format($0.weight)) for \($0.reps)" }.joined(separator: ", "))
                }
                ExerciseSetsSection(
                    sets: sets,
                    pbSetID: pbSet(in: sets)?.persistentModelID,
                    showingAddSetSheet: $showingAddSetSheet,
                    canAlterSets: canAlterSets,
                    onDeleteSet: { set in deleteSet(set) },
                    onEditSet: { set in editingSet = set }
                )
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(exercise?.name ?? "")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Toggle(isOn: Binding(get: { isTimed }, set: { setTimed($0) })) {
                        Label("Timed hold", systemImage: "stopwatch")
                    }
                } label: {
                    Image(systemName: isTimed ? "stopwatch.fill" : "ellipsis")
                }
                .accessibilityLabel("Exercise options")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if plus.isActive { editingNote = true } else { showingPlus = true }
                } label: {
                    Image(systemName: note == nil ? "note.text.badge.plus" : "note.text")
                }
                .accessibilityLabel(note == nil ? "Add a note" : "Edit note")
            }
        }
        .sheet(isPresented: $editingNote) {
            NoteEditor(name: exercise?.name ?? "", text: note ?? "") { saved in
                ExerciseNotes.setNote(saved, for: exercise?.name ?? "")
                note = ExerciseNotes.note(for: exercise?.name ?? "")
            }
        }
        .sheet(isPresented: $showingPlus) {
            NavigationStack { ForgePlusView() }
        }
        .sheet(isPresented: $editingRange) {
            let range = rangeSummary(sets) ?? (8, 12)
            RepRangeEditor(name: exercise?.name ?? "", low: range.low, high: range.high) { low, high in
                if let exercise {
                    Progression.setRange(low, high, on: exercise)
                    MovementReps.save(low, high, for: exercise.name)
                }
            }
        }
        .onAppear(perform: loadWeightStep)
        .sensoryFeedback(.selection, trigger: holdChanges)
        .sheet(isPresented: $showingAddSetSheet) {
            AddSetView { weight, reps in
                addSet(weight: weight, reps: reps)
            }
        }
        .sheet(item: $editingSet) { set in
            EditSetSheetView(
                set: set,
                onUpdateAmrap: { reps, weight in updateAmrapSet(set, reps: reps, weight: weight) },
                onUpdateRegular: { weight, reps in
                    set.weight = weight
                    set.reps = reps
                    editingSet = nil
                },
                onCancel: { editingSet = nil }
            )
        }
        // After the sheets, so the set editor sees these too.
        .environment(\.weightUnit, cycle.weightUnit)
        .environment(\.weightStep, weightStep)
        .environment(\.weightStart, weightStart)
        .environment(\.lastWeight, currentLastWeight)
        .environment(\.isBodyweight, isBodyweight || isTimed)
        .environment(\.isTimed, isTimed)
        .environment(\.showsRepRanges, progressionMode == .ranges)
        .environment(\.restSeconds, restSeconds)
        .environment(\.barWeight, bar)
        .environment(\.smallestPlate, smallestPlate)
        .safeAreaInset(edge: .bottom) { RestTimerBar() }
    }


    /// Counts this exercise in seconds (a plank) or reps, here and wherever it appears.
    private func setTimed(_ timed: Bool) {
        guard let exercise else { return }
        TimedHold.setTimed(exercise.name, timed)
        TimedHold.convert(exercise, toTimed: timed, ranges: Progression.usesRepRanges(cycle))
        holdChanges += 1
        loadWeightStep()
    }
}
