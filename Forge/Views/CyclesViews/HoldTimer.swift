//
//  HoldTimer.swift
//  Forge
//
//  A stopwatch for static holds: start it, hold, stop it, and the seconds fill in.
//  A tap of haptics marks the target and the top of the range.
//

import SwiftUI

struct HoldTimer: View {
    /// The seconds field to fill when the timer stops.
    @Binding var seconds: String
    var target: Int?
    var top: Int?

    @State private var startedAt: Date?
    @State private var buzzed: Set<Int> = []

    var body: some View {
        HStack(spacing: 14) {
            TimelineView(.periodic(from: .now, by: 0.25)) { context in
                let elapsed = startedAt.map { Int(context.date.timeIntervalSince($0)) } ?? 0
                Text(startedAt == nil ? "Hold timer" : TimedHold.text(elapsed))
                    .font(startedAt == nil ? .subheadline.weight(.medium) : .title2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(startedAt == nil ? .secondary : (reached(elapsed) ? Color.green : .primary))
                    .contentTransition(.numericText())
                    .onChange(of: elapsed) { _, now in buzz(at: now) }
            }
            Spacer()
            Button {
                if let startedAt {
                    seconds = String(Int(Date.now.timeIntervalSince(startedAt)))
                    self.startedAt = nil
                } else {
                    buzzed = []
                    startedAt = .now
                }
            } label: {
                Label(startedAt == nil ? "Start" : "Stop", systemImage: startedAt == nil ? "play.fill" : "stop.fill")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(startedAt == nil ? .accentColor : .red)
            .buttonBorderShape(.capsule)
            .accessibilityHint(startedAt == nil ? "Starts timing the hold" : "Stops the timer and fills in the seconds")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemBackground)))
        .sensoryFeedback(.success, trigger: buzzed.count)
    }

    private func reached(_ elapsed: Int) -> Bool { target.map { elapsed >= $0 } ?? false }

    /// One buzz at the target and one at the top of the range.
    private func buzz(at elapsed: Int) {
        for mark in [target, top].compactMap({ $0 }) where elapsed >= mark && !buzzed.contains(mark) {
            buzzed.insert(mark)
        }
    }
}
