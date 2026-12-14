//
//  DayPager.swift
//  Forge
//

import SwiftUI
import SwiftData

/// Every cycle's days, the same way: one week at a time (programs without weeks are one
/// page, or pages of 7), a row of equal-sized day buttons that always fits, and a header with
/// the week and how much of the cycle is done.
struct DayPager: View {
    let days: [TrainingDay]
    let selected: Int
    /// The program's name, for programs whose weeks each have a job (Candito 6 Week).
    var program: String? = nil
    let onSelect: (Int) -> Void

    @State private var page = 0

    /// Days grouped into pages: by "Week N" in their names, else 7 at a time.
    static func pages(_ days: [TrainingDay]) -> [[TrainingDay]] {
        if days.contains(where: { week(of: $0) != nil }) {
            var result: [[TrainingDay]] = []
            var current: Int?
            for day in days {
                let w = week(of: day) ?? current ?? 0
                if w == current { result[result.count - 1].append(day) } else { result.append([day]); current = w }
            }
            return result
        }
        return stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<min($0 + 7, days.count)]) }
    }

    /// The week number in names like "Week 2 - Bench" or "Week 1 · Day 3: …".
    static func week(of day: TrainingDay) -> Int? {
        guard let range = day.dayName.range(of: #"^Week (\d+)"#, options: .regularExpression) else { return nil }
        return Int(day.dayName[range].dropFirst(5))
    }

    /// Days are numbered rather than named for weekdays, so you can train on any day.
    static func weekday(of day: TrainingDay) -> String? { nil }

    /// The day's name without the week, day number or weekday prefixes the pager already shows.
    static func shortName(_ day: TrainingDay) -> String {
        var name = day.dayName
        for pattern in [#"^Week \d+\s*[·\-–]\s*Day \d+\s*[:\-–]?\s*"#, #"^Week \d+\s*[·\-–:]\s*"#,
                        #"^(Mon|Tue|Wed|Thu|Fri|Sat|Sun)\s*·\s*"#] {
            if let r = name.range(of: pattern, options: .regularExpression) { name.removeSubrange(r) }
        }
        // "Lower 1", "Upper 3": the number repeats the day number the pager already shows.
        if let r = name.range(of: #"^(Upper|Lower) \d+"#, options: .regularExpression) {
            name.replaceSubrange(r, with: name[r].hasPrefix("Upper") ? "Upper" : "Lower")
        }
        return name == "Day \(day.dayIndex + 1)" ? "" : name
    }

    /// What kind of week a page is, for programs whose weeks differ: 5/3/1's "5s", "3s", "5/3/1"
    /// and "Deload", read from the main lift's locked sets so older cycles get it too.
    static func weekLabel(_ page: [TrainingDay], week: Int = 0, program: String? = nil) -> String? {
        if page.contains(where: { $0.dayName.localizedCaseInsensitiveContains("deload") }) { return "Deload" }
        // Candito's spreadsheet names each week by its job.
        if program == "Candito 6 Week" {
            let jobs = ["Conditioning", "Hypertrophy", "Overload", "Heavy", "Max test", "Deload"]
            return jobs.indices.contains(week) ? jobs[week] : nil
        }
        guard let main = page.first?.day.min(by: { $0.exerciseIndex < $1.exerciseIndex }) else { return nil }
        let sets = main.orderedSets
        guard sets.count == 3, sets.allSatisfy({ !$0.isEditable }) else { return nil }
        switch sets.compactMap(\.reps) {
        case [5, 5, 5]: return "5s"
        case [3, 3, 3]: return "3s"
        case [5, 3, 1]: return "5/3/1"
        default: return nil
        }
    }

    /// A day's name cut down to fit under its number: "OHP", "Bench", "Upper A".
    static func chipName(_ day: TrainingDay) -> String {
        var name = shortName(day)
        for cut in [" (Deload)", " BBB", " (Lighter)"] { name = name.replacingOccurrences(of: cut, with: "") }
        let short = ["Overhead Press": "OHP", "Bench Press": "Bench", "Incline Bench Press": "Incline",
                     "Arms & Shoulders": "Arms", "Romanian Deadlift": "RDL"]
        for (long, abbr) in short { name = name.replacingOccurrences(of: long, with: abbr) }
        return name
    }

    /// The title above the exercises: "Week 2 · Day 3 · Bench Press", "Mon · Lower A", "Day 2 · Pull".
    /// `includeWeek` is off under the pager, which already shows the week.
    static func title(for day: TrainingDay, in days: [TrainingDay], includeWeek: Bool = true) -> String {
        let pages = pages(days)
        guard let p = pages.firstIndex(where: { $0.contains { $0.dayIndex == day.dayIndex } }),
              let d = pages[p].firstIndex(where: { $0.dayIndex == day.dayIndex }) else { return day.dayName }
        var parts: [String] = []
        if includeWeek && pages.count > 1 { parts.append("Week \(p + 1)") }
        parts.append(weekday(of: day) ?? "Day \(d + 1)")
        let name = shortName(day)
        if !name.isEmpty { parts.append(name) }
        return parts.joined(separator: " · ")
    }

    private var pages: [[TrainingDay]] { Self.pages(days) }
    private var doneCount: Int { days.filter { $0.completedDate != nil }.count }

    /// Turning the page opens the same day of that week (day 4 → day 4), so the workout below
    /// always matches the week shown above it.
    private func go(to newPage: Int) {
        let pages = pages
        guard pages.indices.contains(newPage) else { return }
        let offset = pages[page].firstIndex { $0.dayIndex == selected } ?? 0
        page = newPage
        onSelect(pages[newPage][min(offset, pages[newPage].count - 1)].dayIndex)
    }

    private func pageOf(_ dayIndex: Int) -> Int {
        pages.firstIndex { $0.contains { $0.dayIndex == dayIndex } } ?? 0
    }

    var body: some View {
        let pages = pages
        let current = pages.isEmpty ? [] : pages[min(page, pages.count - 1)]
        VStack(spacing: 10) {
            HStack {
                if pages.count > 1 {
                    Button { go(to: page - 1) } label: { Image(systemName: "chevron.left").frame(width: 32, height: 32) }
                        .disabled(page == 0)
                        .accessibilityLabel("Previous week")
                    HStack(spacing: 6) {
                        Text("Week \(page + 1) of \(pages.count)")
                            .font(.subheadline.weight(.semibold))
                        if let label = Self.weekLabel(current, week: min(page, pages.count - 1), program: program) {
                            Text(label)
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(Capsule().fill(label == "Deload" ? Color.orange.opacity(0.25) : Color.accentColor.opacity(0.2)))
                        }
                    }
                    Button { go(to: page + 1) } label: { Image(systemName: "chevron.right").frame(width: 32, height: 32) }
                        .disabled(page >= pages.count - 1)
                        .accessibilityLabel("Next week")
                } else {
                    Text("Training days")
                        .font(.subheadline.weight(.semibold))
                        .frame(height: 32)
                }
                Spacer()
                Text("\(doneCount) of \(days.count) done")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                ForEach(Array(current.enumerated()), id: \.element.dayIndex) { offset, day in
                    chip(day, number: offset + 1)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(.systemBackground))
        .overlay(alignment: .bottom) {
            Rectangle().frame(height: 0.5).foregroundStyle(Color(.separator))
        }
        .onAppear { page = pageOf(selected) }
        .onChange(of: selected) { _, new in page = pageOf(new) }
        .gesture(DragGesture(minimumDistance: 30).onEnded { value in
            if value.translation.width < -40, page < pages.count - 1 { go(to: page + 1) }
            if value.translation.width > 40, page > 0 { go(to: page - 1) }
        })
        .animation(.snappy, value: page)
    }

    private func chip(_ day: TrainingDay, number: Int) -> some View {
        let isSelected = day.dayIndex == selected
        let isDone = day.completedDate != nil
        let weekday = Self.weekday(of: day)
        return Button {
            onSelect(day.dayIndex)
        } label: {
            VStack(spacing: 2) {
                HStack(spacing: 3) {
                    Text(weekday ?? "\(number)")
                        .font(weekday == nil ? .headline.monospacedDigit() : .subheadline.weight(.semibold))
                    if isDone { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)) }
                }
                let name = Self.chipName(day)
                if !name.isEmpty {
                    Text(name)
                        .font(.caption2.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .opacity(isSelected ? 0.9 : 0.7)
                }
            }
            .padding(.horizontal, 3)
            .foregroundStyle(isSelected ? Color.white : (isDone ? Color.green : Color.primary))
            .frame(maxWidth: 76)
            .frame(height: 52)
            .background(RoundedRectangle(cornerRadius: 12)
                .fill(isSelected ? Color.accentColor : Color(.secondarySystemBackground)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Self.title(for: day, in: days))\(isDone ? ", done" : "")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension Exercise {
    /// A single item with nothing to log (a run, a session): ticked off rather than opened.
    var isCheckOff: Bool {
        sets.count == 1 && sets[0].reps == nil && sets[0].weight == nil && !sets[0].isAmrap
    }
}

/// A run or session on a training day: its description and a big tick.
struct CheckOffRow: View {
    let exercise: Exercise
    let onToggle: () -> Void

    var body: some View {
        let done = exercise.sets.first?.isCompleted ?? false
        Button(action: onToggle) {
            HStack(spacing: 14) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.title)
                    .foregroundStyle(done ? Color.green : Color.secondary)
                    .contentTransition(.symbolEffect(.replace))
                VStack(alignment: .leading, spacing: 3) {
                    let parts = exercise.name.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                    Text(parts.first ?? exercise.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    if parts.count > 1 {
                        Text(parts[1].prefix(1).uppercased() + parts[1].dropFirst())
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Text(done ? "Done" : "Tap to tick off. Log distance in Running if you like.")
                        .font(.caption)
                        .foregroundStyle(done ? Color.green : Color.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(done ? "Done" : "Not done")
    }
}
