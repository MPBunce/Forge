//
//  ActivityView.swift
//  Forge
//
//  Week-by-week grids, one per habit, in the style of the GitHub widget:
//  a square is filled when that habit was completed that day (no heat shading).
//

import SwiftUI
import SwiftData

// MARK: - Completion records

/// Works out which days each habit was completed from the app's data.
struct ActivityRecords {
    let cycles: [Cycles]
    var runPlans: [RunPlan] = []
    var races: [RaceResult] = []
    var singleRuns: [LoggedRun] = []
    let dailyItems: [DailyWorkItem]
    let dailyEntries: [DailyWorkEntry]
    let stretchEntries: [StretchEntry]
    let stepsByDay: [Date: Int]
    let stepGoal: Int

    private var calendar: Calendar { .current }

    func completedDays(for metric: ActivityMetric) -> Set<Date> {
        switch metric {
        case .workout:
            return Set(cycles.flatMap { $0.trainingDays.compactMap(\.completedDate) }.map(calendar.startOfDay))
        case .running:
            let planRuns = runPlans.flatMap { $0.sessions.compactMap(\.completedDate) }
            return Set((planRuns + races.map(\.date) + singleRuns.map(\.date)).map(calendar.startOfDay))
        case .steps:
            return Set(stepsByDay.filter { $0.value >= stepGoal }.keys)
        case .stretching:
            return Set(stretchEntries.map { calendar.startOfDay(for: $0.day) })
        case .dailyWork:
            return dailyWorkCompletedDays
        }
    }

    private func itemsExisting(on day: Date) -> [DailyWorkItem] {
        dailyItems
            .filter { calendar.startOfDay(for: $0.createdAt) <= day }
            .sorted { $0.order < $1.order }
    }

    /// A day counts when every daily-work item that existed that day hit its target.
    private var dailyWorkCompletedDays: Set<Date> {
        let byDay = Dictionary(grouping: dailyEntries) { calendar.startOfDay(for: $0.day) }
        var done = Set<Date>()
        for (day, entries) in byDay {
            let items = itemsExisting(on: day)
            guard !items.isEmpty else { continue }
            let allHit = items.allSatisfy { item in
                (entries.first { $0.itemID == item.id }?.reps ?? 0) >= item.dailyTarget
            }
            if allHit { done.insert(day) }
        }
        return done
    }
}

/// Week columns of 7 days, oldest first, ending with the current week.
func weekColumns(count: Int, endingWeeksAgo offset: Int = 0) -> [[Date]] {
    let calendar = Calendar.current
    guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: Date())?.start,
          let lastWeek = calendar.date(byAdding: .weekOfYear, value: -offset, to: thisWeek),
          let firstWeek = calendar.date(byAdding: .weekOfYear, value: -(count - 1), to: lastWeek) else { return [] }
    return (0..<count).compactMap { week in
        guard let weekStart = calendar.date(byAdding: .weekOfYear, value: week, to: firstWeek) else { return nil }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekStart) }
    }
}

// MARK: - Activity overview

struct ActivityView: View {
    @Query private var cycles: [Cycles]
    @Query private var runPlans: [RunPlan]
    @Query private var races: [RaceResult]
    @Query private var singleRuns: [LoggedRun]
    @Query private var dailyItems: [DailyWorkItem]
    @Query private var dailyEntries: [DailyWorkEntry]
    @Query private var stretchEntries: [StretchEntry]
    @Query private var settings: [Settings]

    /// How many weeks each grid shows, like GitHub's medium widget.
    static let weekCount = 16

    @State private var stepsByDay: [Date: Int] = [:]
    @State private var stepCounter = StepCounter()

    private var stepGoal: Int { settings.first?.dailyStepGoal ?? 10000 }

    private var records: ActivityRecords {
        ActivityRecords(cycles: cycles, runPlans: runPlans, races: races, singleRuns: singleRuns, dailyItems: dailyItems, dailyEntries: dailyEntries,
                        stretchEntries: stretchEntries, stepsByDay: stepsByDay, stepGoal: stepGoal)
    }

    var body: some View {
        let weeks = weekColumns(count: Self.weekCount)
        let records = records
        ScrollView {
            VStack(spacing: 16) {
                ForEach(ActivityMetric.allCases) { metric in
                    NavigationLink {
                        ActivityHistoryView(metric: metric)
                    } label: {
                        WeekGridCard(metric: metric, weeks: weeks, completedDays: records.completedDays(for: metric))
                    }
                    .buttonStyle(.plain)
                }

                Text("Tap a card to see its full history. Step Goal uses your current goal of \(stepGoal.formatted()) steps.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .task {
            let calendar = Calendar.current
            guard let start = weeks.first?.first,
                  let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date())) else { return }
            stepsByDay = await stepCounter.dailySteps(from: start, to: end)
        }
    }
}

// MARK: - Full history for one habit

// MARK: - Grids

#Preview {
    NavigationStack {
        ActivityView()
    }
    .modelContainer(for: [Cycles.self, DailyWorkItem.self, DailyWorkEntry.self, StretchEntry.self, Settings.self], inMemory: true)
}
