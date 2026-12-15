//
//  NextCycleSheet.swift
//  Forge
//
//  Starts the next cycle of a finished program. Programs built on training maxes (5/3/1,
//  nSuns) raise them first: 5 lb on bench and press, 10 lb on squat and deadlift.
//

import SwiftUI
import SwiftData

extension ProgramType {
    var usesTrainingMaxes: Bool {
        switch self {
        case .fiveThreeOneBasicProgram, .fiveThreeOneBBBProgram,
             .nSuns4Days, .nSuns5Days, .nSuns6DaysSquat, .nSuns6DaysDeadlift, .candito6Week, .buildingTheMonolith: true
        default: false
        }
    }
}

extension Template {
    /// The built-in program a cycle was started from, if it still exists.
    static func named(_ name: String) -> Template? {
        loadTemplates().first { $0.name == name }
    }
}

/// How much to raise a training max, from the finished cycle's AMRAP sets.
/// 5/3/1: the standard increase if you got the reps on the + sets, otherwise hold.
/// nSuns: by reps on the heaviest + set: 0–1 hold, 2–3 a little, 4–5 more, 6+ the most.
enum TrainingMaxSuggestion {
    struct Suggestion: Equatable {
        let increase: Double
        let reason: String
    }

    /// Names each lift goes by in the programs (normalised).
    static func keys(for lift: NextCycleSheet.Lift) -> Set<String> {
        switch lift {
        case .squat: ["squat"]
        case .bench: ["benchpress", "bench"]
        case .deadlift: ["deadlift"]
        case .press: ["overheadpress", "press", "ohp"]
        }
    }

    static func suggest(for lift: NextCycleSheet.Lift, cycle: Cycles?, program: ProgramType, step: Double,
                        current: Double = 0) -> Suggestion {
        if program == .candito6Week { return candito(for: lift, cycle: cycle, step: step, current: current) }
        let small = step
        let large = lift.isLower ? step * 2 : step
        let standard = Suggestion(increase: large, reason: "Standard increase")
        guard let cycle else { return standard }
        let keys = keys(for: lift)
        // The training-max sets for this lift: + sets with reps logged.
        let plusSets = cycle.trainingDays.flatMap(\.day)
            .filter { !$0.canAlterSets && keys.contains(PersonalBests.key($0.name)) }
            .flatMap(\.sets)
            .filter { $0.isAmrap && $0.amrapTargetReps != nil && $0.completionStatus != .notStarted && $0.reps != nil }
        guard let top = plusSets.max(by: { ($0.weight ?? 0, $0.reps ?? 0) < ($1.weight ?? 0, $1.reps ?? 0) }),
              let reps = top.reps, let target = top.amrapTargetReps else {
            return Suggestion(increase: large, reason: "No + sets logged, so the standard increase")
        }
        let at = top.weight.map { " at \(WeightConverter.format($0))" } ?? ""
        let done = "\(reps) reps on the \(target)+ set\(at)"
        switch program {
        case .nSuns4Days, .nSuns5Days, .nSuns6DaysSquat, .nSuns6DaysDeadlift:
            if reps <= 1 { return Suggestion(increase: 0, reason: "\(done): hold") }
            if reps <= 3 { return Suggestion(increase: small, reason: done) }
            if reps <= 5 { return Suggestion(increase: large, reason: done) }
            return Suggestion(increase: lift.isLower ? step * 3 : step * 2, reason: done)
        default:
            if reps < target { return Suggestion(increase: 0, reason: "\(done): missed, so hold") }
            return Suggestion(increase: large, reason: done)
        }
    }
}

extension TrainingMaxSuggestion {
    /// Candito's week 5 projection: the 1-4 rep set at 97.5% gives the new 1RM,
    /// weight × 1.03 for 2 reps, × 1.06 for 3, × 1.09 for 4. A single keeps the max; a miss drops it 2.5%.
    static func candito(for lift: NextCycleSheet.Lift, cycle: Cycles?, step: Double, current: Double) -> Suggestion {
        if lift == .press { return Suggestion(increase: 0, reason: "Not used by Candito") }
        let keys = keys(for: lift)
        let test = cycle?.trainingDays
            .filter { $0.dayName.hasPrefix("Week 5") }
            .flatMap(\.day)
            .filter { !$0.canAlterSets && keys.contains(PersonalBests.key($0.name)) }
            .flatMap(\.sets)
            .first { $0.isAmrap && $0.amrapTargetReps == 1 }
        guard let test, test.completionStatus != .notStarted, let weight = test.weight, let reps = test.reps else {
            return Suggestion(increase: 0, reason: "No week 5 test logged, so hold")
        }
        let at = "\(reps) at \(WeightConverter.format(weight))"
        if reps < 1 || test.completionStatus == .failed {
            return Suggestion(increase: -((current * 0.025) / step).rounded() * step, reason: "Missed the week 5 set: down 2.5%")
        }
        if reps == 1 { return Suggestion(increase: 0, reason: "\(at): hold") }
        let projected = weight * (1 + 0.03 * Double(min(reps, 4) - 1))
        let increase = ((projected - current) / step).rounded(.down) * step
        return Suggestion(increase: increase, reason: "\(at) → \(WeightConverter.format(projected)) projected")
    }
}

struct NextCycleSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var settings: [Settings]
    @Query private var cycles: [Cycles]

    let template: Template
    /// The finished cycle, to base the increases on.
    var cycle: Cycles? = nil
    var onStart: () -> Void = {}
    @State private var reasons: [Lift: String] = [:]

    /// New training maxes in the lifter's unit, keyed by lift.
    @State private var maxes: [Lift: Double] = [:]
    /// The maxes before this sheet changed them, captured once so they don't jump on save.
    @State private var previous: [Lift: Double] = [:]

    enum Lift: String, CaseIterable, Identifiable {
        case squat = "Squat", bench = "Bench Press", deadlift = "Deadlift", press = "Overhead Press"
        var id: Self { self }
        var isLower: Bool { self == .squat || self == .deadlift }
    }

    private var userSettings: Settings? { settings.first }
    private var usesKg: Bool { userSettings?.usesKilograms ?? false }
    private var unit: String { usesKg ? "kg" : "lbs" }
    private var step: Double { usesKg ? 2.5 : 5 }

    var body: some View {
        NavigationStack {
            List {
                if template.programType.usesTrainingMaxes {
                    Section {
                        ForEach(Lift.allCases) { lift in
                            Stepper(value: binding(for: lift), in: 0...2000, step: step) {
                                VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(lift.rawValue)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                    Spacer(minLength: 4)
                                    Text("\(WeightConverter.format(previous[lift] ?? 0)) → ")
                                        .foregroundStyle(.secondary)
                                    + Text("\(WeightConverter.format(maxes[lift] ?? 0)) \(unit)")
                                        .fontWeight(.semibold)
                                }
                                .monospacedDigit()
                                .lineLimit(1)
                                if let reason = reasons[lift] {
                                    Text(reason)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                }
                            }
                        }
                    } header: {
                        Text("New Training Maxes")
                    } footer: {
                        Text("Suggested from your + sets this cycle. Adjust any of them before you start.")
                    }
                } else {
                    Section {
                        Text("Start a fresh copy of \(template.name). Each exercise starts from the weight you used last.")
                            .foregroundStyle(.secondary)
                    }
                }
                if !carriedSwaps.isEmpty {
                    Section {
                        let names = dayNames
                        ForEach(carriedSwaps.sorted(by: { $0.key < $1.key }), id: \.key) { slot, now in
                            LabeledContent(now) {
                                Text("instead of \(slot.lift)" + (names[slot.day].map { " · \($0)" } ?? ""))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } header: {
                        Text("Your swaps carry over")
                    }
                }
            }
            .navigationTitle("Next Cycle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") { start() }.fontWeight(.semibold)
                }
            }
            .onAppear(perform: load)
        }
        .presentationDetents([.medium, .large])
    }

    private func current(_ lift: Lift) -> Double {
        guard let s = userSettings else { return 0 }
        let lbs: Double = switch lift {
        case .squat: s.squatMax
        case .bench: s.benchPressMax
        case .deadlift: s.deadliftMax
        case .press: s.overheadPressMax
        }
        return usesKg ? (WeightConverter.lbsToKg(lbs) * 2).rounded() / 2 : lbs
    }

    private func binding(for lift: Lift) -> Binding<Double> {
        Binding(get: { maxes[lift] ?? 0 }, set: { maxes[lift] = $0 })
    }

    private func load() {
        guard maxes.isEmpty else { return }
        for lift in Lift.allCases {
            let suggestion = TrainingMaxSuggestion.suggest(for: lift, cycle: cycle, program: template.programType,
                                                           step: step, current: current(lift))
            previous[lift] = current(lift)
            maxes[lift] = current(lift) + suggestion.increase
            reasons[lift] = suggestion.reason
        }
    }

    /// The program's day names by slot position, to say which day each swap is on.
    private var dayNames: [Int: String] {
        let settings = UserSettings(from: userSettings ?? Settings.defaultSettings)
        let days = ExerciseSwaps.days(in: template.programType.createProgram(with: settings).generateDays(with: settings))
        return Dictionary(days.map { ($0.position, $0.name) }, uniquingKeysWith: { a, _ in a })
    }

    private var carriedSwaps: [ExerciseSwaps.Slot: String] {
        guard let s = userSettings else { return [:] }
        return ExerciseSwaps.lastUsed(for: template, in: cycles, settings: UserSettings(from: s))
    }

    private func start() {
        let s = userSettings ?? {
            let new = Settings.defaultSettings
            context.insert(new)
            return new
        }()
        if template.programType.usesTrainingMaxes {
            let toLbs: (Double) -> Double = usesKg ? WeightConverter.kgToLbs : { $0 }
            s.squatMax = toLbs(maxes[.squat] ?? 0)
            s.benchPressMax = toLbs(maxes[.bench] ?? 0)
            s.deadliftMax = toLbs(maxes[.deadlift] ?? 0)
            s.overheadPressMax = toLbs(maxes[.press] ?? 0)
        }
        // Swaps come from the cycle as it stood, before the maxes above changed.
        let swaps = carriedSwaps
        context.insert(template.createCycle(with: UserSettings(from: s), swaps: swaps))
        try? context.save()
        onStart()
        dismiss()
    }
}

/// Shown at the top of a finished cycle.
struct CycleFinishedBanner: View {
    let template: Template
    var cycle: Cycles? = nil
    var onStart: () -> Void

    @State private var showingNext = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Cycle complete", systemImage: "checkmark.seal.fill")
                .font(.headline)
                .foregroundStyle(.green)
            Text(template.programType.usesTrainingMaxes
                 ? "See how much to raise each training max, then start the next cycle."
                 : "Start the next round of \(template.name).")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button {
                showingNext = true
            } label: {
                Text("Start Next Cycle")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
        }
        .padding(.vertical, 6)
        .sheet(isPresented: $showingNext) {
            NextCycleSheet(template: template, cycle: cycle, onStart: onStart)
        }
    }
}
