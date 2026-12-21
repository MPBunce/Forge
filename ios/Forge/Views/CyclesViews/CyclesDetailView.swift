import SwiftUI
import SwiftData

struct CyclesDetailView: View {
    @Environment(\.modelContext) var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Cycles.startDate, order: .reverse)
    private var cycles: [Cycles]

    let cycleId: UUID
    @State private var selectedDayIndex: Int = -1
    @State private var addingExercise = false
    @State private var showingPlus = false
    /// The exercise being swapped in a running cycle (Forge Plus).
    @State private var swapping: Exercise?
    private var plus = ForgePlus.shared

    private var selectedCycle: Cycles? {
        cycles.first { $0.id == cycleId }
    }

    private var validSelectedDayIndex: Int {
        guard let cycle = selectedCycle, !cycle.trainingDays.isEmpty else { return 0 }
        let sortedDays = cycle.trainingDays.sorted(by: { $0.dayIndex < $1.dayIndex })
        
        // Until a day is picked, open on the next day to do.
        if cycle.trainingDays.contains(where: { $0.dayIndex == selectedDayIndex }) {
            return selectedDayIndex
        } else {
            return cycle.nextDay?.dayIndex ?? sortedDays.first?.dayIndex ?? 0
        }
    }

    init(cycleId: UUID) {
        self.cycleId = cycleId
        let predicate = #Predicate<Cycles> { cycle in
            cycle.id == cycleId
        }
        self._cycles = Query(filter: predicate)
    }

    var body: some View {
        let cycle = selectedCycle

        return Group {
            if let cycle = cycle {
                VStack(spacing: 0) {
                    if cycle.trainingDays.isEmpty {
                        emptyStateView
                    } else {
                        DayPager(days: sortedTrainingDays(for: cycle), selected: validSelectedDayIndex, program: cycle.template) {
                            selectedDayIndex = $0
                        }
                        exercisesList(for: cycle)
                    }
                }
            } else {
                cycleNotFoundView
            }
        }
        .environment(\.weightUnit, cycle?.weightUnit ?? "lbs")
        .environment(\.showsRepRanges, cycle.map(Progression.usesRepRanges) ?? false)
        .navigationTitle(cycle?.template ?? "Cycle Detail")
        .navigationBarTitleDisplayMode(.inline)

        .navigationDestination(isPresented: $showingPlus) { ForgePlusView() }
        .sheet(item: $swapping) { exercise in
            NavigationStack {
                ExerciseSwapPicker(
                    lift: ExerciseSwaps.split(exercise.name).base,
                    choice: Binding(get: { ExerciseSwaps.split(exercise.name).base },
                                    set: { swap(exercise, to: $0) }),
                    note: "Changes it on this day and every day still to do. Finished days keep what you did.",
                    programLift: programLift(for: exercise)
                )
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { swapping = nil } }
                }
            }
        }
        .safeAreaInset(edge: .bottom) { RestTimerBar() }
        .onAppear {
            // Open on the next day to do.
            if selectedDayIndex < 0, let cycle {
                let days = sortedTrainingDays(for: cycle)
                selectedDayIndex = (days.first { $0.completedDate == nil } ?? days.last)?.dayIndex ?? 0
            }
        }
    }

    private var emptyStateView: some View {
        ContentUnavailableView(
            label: {
                Label("No Training Days", systemImage: "calendar.badge.exclamationmark")
            },
            description: {
                Text("This cycle has no training days.")
            }
        )
    }

    private var cycleNotFoundView: some View {
        ContentUnavailableView(
            label: {
                Label("Cycle Not Found", systemImage: "exclamationmark.triangle")
            },
            description: {
                Text("The requested cycle could not be found.")
            }
        )
    }

    private func exercisesList(for cycle: Cycles) -> some View {
        List {
            if cycle.isCompleted, let template = Template.named(cycle.template) {
                Section {
                    CycleFinishedBanner(template: template, cycle: cycle) { dismiss() }
                }
            }
            if let selectedDay = cycle.trainingDays.first(where: { $0.dayIndex == validSelectedDayIndex }) {
                Section(header:
                    HStack(alignment: .firstTextBaseline) {
                        Text(DayPager.title(for: selectedDay, in: sortedTrainingDays(for: cycle), includeWeek: false))
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .textCase(nil)
                            .lineLimit(2)
                        Spacer()
                        Button {
                            toggleDayCompletion(selectedDay)
                        } label: {
                            Label(selectedDay.completedDate != nil ? "Done" : "Mark Done",
                                  systemImage: selectedDay.completedDate != nil ? "checkmark.circle.fill" : "circle")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(selectedDay.completedDate != nil ? Color.green : Color.accentColor)
                        }
                        .buttonStyle(.plain)
                        .textCase(nil)
                    }
                ) {
                    ForEach(sortedExercises(for: selectedDay), id: \.exerciseIndex) { exercise in
                        if exercise.isCheckOff {
                            // A run or other session with nothing to log: tick it off right here.
                            CheckOffRow(exercise: exercise) { toggleCheckOff(exercise, on: selectedDay) }
                                .deleteDisabled(!plus.isActive)
                        } else {
                            NavigationLink(destination: ExerciseDetailView(
                                cycle: cycle,
                                dayIndex: selectedDay.dayIndex,
                                exerciseIndex: exercise.exerciseIndex
                            )) {
                                ExerciseRowView(exercise: exercise)
                            }
                            .deleteDisabled(!plus.isActive)
                            .contextMenu {
                                Button("Swap Exercise", systemImage: "arrow.left.arrow.right") {
                                    if plus.isActive { swapping = exercise } else { showingPlus = true }
                                }
                            }
                        }
                    }
                    .onDelete { offsets in
                        let exercises = sortedExercises(for: selectedDay)
                        let removed = Set(offsets.map { exercises[$0].exerciseIndex })
                        selectedDay.day.removeAll { removed.contains($0.exerciseIndex) }
                    }
                    .onMove { from, to in
                        var exercises = sortedExercises(for: selectedDay)
                        exercises.move(fromOffsets: from, toOffset: to)
                        selectedDay.reorder(exercises, in: cycle)
                        try? context.save()
                    }
                }

                Section {
                    Button {
                        if plus.isActive { addingExercise = true } else { showingPlus = true }
                    } label: {
                        HStack {
                            Label("Add Exercise", systemImage: plus.isActive ? "plus" : "lock")
                            if !plus.isActive {
                                Spacer()
                                PlusBadge()
                            }
                        }
                    }
                } footer: {
                    Text(plus.isActive
                         ? "Adds to this day only. Hold and drag an exercise to move it, swipe to remove it."
                         : "Hold and drag an exercise to move it. Your order carries into your next cycle.")
                }
                .sheet(isPresented: $addingExercise) {
                    NavigationStack {
                        AddExerciseView(ranges: selectedCycle.map(Progression.usesRepRanges) ?? false) { name, sets, reps, top in
                            let next = (selectedDay.day.map(\.exerciseIndex).max() ?? -1) + 1
                            let exercise = Exercise(exerciseIndex: next, name: name, sets: SetScheme.straight(sets, reps: reps))
                            if let top { Progression.setRange(reps, top, on: exercise) }
                            selectedDay.day.append(exercise)
                        }
                    }
                    .presentationDetents([.medium, .large])
                }
            }
        }
    }
    
    /// Ticks a session off, and completes the day when everything on it is a finished session.
    private func toggleCheckOff(_ exercise: Exercise, on day: TrainingDay) {
        guard let set = exercise.orderedSets.first else { return }
        withAnimation {
            set.completionStatus = set.isCompleted ? .notStarted : .completedSuccessfully
            let allSessions = day.day.allSatisfy(\.isCheckOff)
            if allSessions {
                day.completedDate = day.day.allSatisfy { $0.sets.allSatisfy(\.isCompleted) } ? (day.completedDate ?? Date()) : nil
            }
        }
        try? context.save()
    }

    /// The program's own lift in this exercise's slot, or nil for custom programs and added exercises.
    private func programLift(for exercise: Exercise) -> String? {
        guard let cycle = selectedCycle, let template = Template.named(cycle.template) else { return nil }
        let settings = UserSettings(from: Settings.defaultSettings)
        let days = template.programType.createProgram(with: settings).generateDays(with: settings)
        guard let day = exercise.trainingDay,
              let slot = days.first(where: { $0.dayIndex == day.dayIndex })?
                .day.first(where: { $0.exerciseIndex == exercise.exerciseIndex }) else { return nil }
        return ExerciseSwaps.split(slot.name).base
    }

    /// Renames a lift on the open day and, in programs that run by the week, the same day in
    /// weeks not yet done, keeping sets and reps. Other days with that lift keep theirs.
    private func swap(_ exercise: Exercise, to replacement: String) {
        guard let cycle = selectedCycle else { return }
        let lift = ExerciseSwaps.split(exercise.name).base
        let name = replacement.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, name != lift else { return }
        // Rep-range programs suggest the new movement's own range; swapping back restores the program's.
        let ranges = Progression.usesRepRanges(cycle)
        let program: [TrainingDay]? = ranges ? Template.named(cycle.template).map {
            let settings = UserSettings(from: Settings.defaultSettings)
            let days = $0.programType.createProgram(with: settings).generateDays(with: settings)
            MovementReps.applyTops(to: days)
            return days
        } : nil
        guard let open = exercise.trainingDay else { return }
        let position = ExerciseSwaps.positions(in: cycle.trainingDays)
        let days = cycle.trainingDays.filter {
            $0.dayIndex == open.dayIndex
                || ($0.completedDate == nil && position[$0.dayIndex] == position[open.dayIndex])
        }
        ExerciseSwaps.apply([lift: name], to: days, retarget: ranges, program: program)
        try? context.save()
        swapping = nil
    }

    private func toggleDayCompletion(_ trainingDay: TrainingDay) {
        if trainingDay.completedDate != nil {
            trainingDay.completedDate = nil
        } else {
            trainingDay.completedDate = Date()
        }
        // Save now so the Training list and Today pick it up straight away, not at the next autosave.
        try? context.save()
    }
    
    /// "Day 2: Upper A", or just "Day 2" when the day has no name of its own.
    private func dayLabel(_ day: TrainingDay) -> String {
        let number = "Day \(day.dayIndex + 1)"
        return day.dayName == number ? number : "\(number): \(day.dayName)"
    }

    private func sortedTrainingDays(for cycle: Cycles) -> [TrainingDay] {
        cycle.trainingDays.sorted(by: { $0.dayIndex < $1.dayIndex })
    }

    private func sortedExercises(for day: TrainingDay) -> [Exercise] {
        day.orderedExercises
    }
}
