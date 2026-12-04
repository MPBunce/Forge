//
//  RunPlanDetailView.swift
//  Forge
//

import SwiftUI
import SwiftData

struct RunPlanDetailView: View {
    @Bindable var plan: RunPlan
    @State private var openSession: RunSession?

    private var weeks: [(week: Int, sessions: [RunSession])] {
        Dictionary(grouping: plan.orderedSessions, by: \.week)
            .sorted { $0.key < $1.key }
            .map { ($0.key, $0.value) }
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(plan.completedCount) of \(plan.sessions.count) runs done")
                        .font(.subheadline.weight(.semibold))
                    SwiftUI.ProgressView(value: Double(plan.completedCount), total: Double(max(plan.sessions.count, 1)))
                        .tint(.orange)
                }
                .padding(.vertical, 4)
            }

            ForEach(weeks, id: \.week) { week in
                Section("Week \(week.week)") {
                    ForEach(week.sessions) { session in
                        RunSessionRow(session: session,
                                      isNext: session.id == plan.nextSession?.id,
                                      onToggle: { toggle(session) },
                                      onOpen: { openSession = session })
                    }
                }
            }
        }
        .navigationTitle(plan.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $openSession) { session in
            RunSessionSheet(plan: plan, sessionID: session.id)
        }
    }

    private func toggle(_ session: RunSession) {
        withAnimation {
            plan.setCompleted(session.id, on: session.isCompleted ? nil : Date())
        }
    }
}

struct RunSessionRow: View {
    let session: RunSession
    var isNext: Bool = false
    let onToggle: () -> Void
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: session.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(session.isCompleted ? .green : .secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(session.isCompleted ? "Mark not done" : "Mark done")

            Button(action: onOpen) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("Run \(session.number)")
                                .foregroundStyle(.primary)
                            if isNext {
                                Text("NEXT")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.orange)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.orange.opacity(0.15), in: Capsule())
                            }
                        }
                        Text(session.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if let date = session.completedDate {
                            Text("Done \(date.formatted(.dateTime.month(.abbreviated).day()))")
                                .font(.caption2)
                                .foregroundStyle(.green)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 2)
    }
}

/// A session's segments, with the guided timer for timed runs and a manual tick-off.
struct RunSessionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var plan: RunPlan
    let sessionID: UUID
    @State private var guiding = false
    @State private var loggingRace = false
    @State private var distanceText = ""
    @State private var timeText = ""
    @FocusState private var distanceFocused: Bool

    private var session: RunSession? { plan.sessions.first { $0.id == sessionID } }

    var body: some View {
        NavigationStack {
            if let session {
                List {
                    Section {
                        if session.isTimed {
                            Button {
                                guiding = true
                            } label: {
                                Label("Start Guided Run", systemImage: "play.circle.fill")
                            }
                        }
                        if let race = session.raceDistance {
                            Button {
                                loggingRace = true
                            } label: {
                                Label("Log \(race.name) Result", systemImage: "flag.checkered")
                            }
                            .sheet(isPresented: $loggingRace) {
                                LogRaceSheet(initialDistance: race)
                            }
                        }
                        if session.isCompleted {
                            LabeledContent {
                                HStack(spacing: 4) {
                                    TextField(session.isTimed ? "Enter" : session.runningKilometres.formatted(.number.precision(.fractionLength(0...1))),
                                              text: $distanceText)
                                        .keyboardType(.decimalPad)
                                        .multilineTextAlignment(.trailing)
                                        .focused($distanceFocused)
                                        .frame(maxWidth: 90)
                                    Text("km").foregroundStyle(.secondary)
                                }
                            } label: {
                                Label("Distance", systemImage: "ruler")
                            }
                            if !session.isTimed {
                                LabeledContent {
                                    TextField("h:mm:ss", text: $timeText)
                                        .keyboardType(.numbersAndPunctuation)
                                        .multilineTextAlignment(.trailing)
                                        .frame(maxWidth: 110)
                                } label: {
                                    Label("Time", systemImage: "stopwatch")
                                }
                                if let seconds = session.loggedSeconds,
                                   let pace = RaceTime.pace(seconds: seconds, kilometres: session.loggedKilometres ?? session.runningKilometres) {
                                    LabeledContent("Pace", value: pace)
                                }
                            }
                        }
                        Button {
                            plan.setCompleted(session.id, on: session.isCompleted ? nil : Date())
                            if session.isTimed && !session.isCompleted {
                                // Stay open so the distance can be entered.
                                distanceFocused = true
                            } else {
                                dismiss()
                            }
                        } label: {
                            Label(session.isCompleted ? "Mark Not Done" : "Mark Done",
                                  systemImage: session.isCompleted ? "arrow.uturn.backward" : "checkmark.circle")
                        }
                    } footer: {
                        if session.isCompleted && session.isTimed && session.loggedKilometres == nil {
                            Text("Add how far you ran so it counts towards your distance badges.")
                        }
                    }

                    Section {
                        ForEach(Array(session.segments.enumerated()), id: \.offset) { index, segment in
                            SegmentRow(index: index, segment: segment)
                        }
                    } footer: {
                        if session.isTimed {
                            Text("About \(session.totalSeconds / 60) minutes including warm-up and cool-down.")
                        } else {
                            Text("Run at an easy, conversational pace unless it's race day.")
                        }
                    }
                }
                .navigationTitle(session.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }.fontWeight(.semibold)
                    }
                }
                .fullScreenCover(isPresented: $guiding) {
                    GuidedRunView(session: session) {
                        plan.setCompleted(session.id, on: Date())
                        // Back on this sheet, ready for the distance.
                        distanceFocused = true
                    }
                }
                .onAppear {
                    distanceText = session.loggedKilometres.map { RunSegment.formatKm($0).replacingOccurrences(of: " km", with: "") } ?? ""
                    timeText = session.loggedSeconds.map(RaceTime.format) ?? ""
                }
                .onChange(of: timeText) { _, text in
                    plan.setTime(session.id, seconds: text.isEmpty ? nil : RaceTime.parse(text))
                }
                .onChange(of: distanceText) { _, text in
                    let value = Double(text.replacingOccurrences(of: ",", with: "."))
                    plan.setDistance(session.id, kilometres: text.isEmpty ? nil : value)
                }
            }
        }
    }
}

private struct SegmentRow: View {
    let index: Int
    let segment: RunSegment

    var body: some View {
        HStack(spacing: 12) {
            Text("\(index + 1)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 20)
            Image(systemName: segment.kind.isRunning ? "figure.run" : "figure.walk")
                .foregroundStyle(segment.kind.isRunning ? .orange : .green)
                .frame(width: 24)
            Text(segment.label)
        }
    }
}
