//
//  RunPlansView.swift
//  Forge
//
//  The Running side of the Cycles tab: running plans, kept apart from strength cycles.
//

import SwiftUI
import SwiftData

/// List of running plans; lives inside the Cycles tab's navigation stack.
struct RunPlansList: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \RunPlan.startDate, order: .reverse) private var plans: [RunPlan]
    @Binding var showingAddPlan: Bool

    var body: some View {
        List {
            // Plans first: the next run to do matters more than the log of past ones.
            Section("Plans") {
                if plans.isEmpty {
                    Button {
                        showingAddPlan = true
                    } label: {
                        Label("Add a Running Plan", systemImage: "figure.run")
                    }
                }
                ForEach(plans) { plan in
                    NavigationLink {
                        RunPlanDetailView(plan: plan)
                    } label: {
                        RunPlanRow(plan: plan)
                    }
                }
                .onDelete { offsets in
                    for index in offsets { context.delete(plans[index]) }
                }
            }

            SingleRunsSection()
            RacesSection()
        }
        .sheet(isPresented: $showingAddPlan) {
            RunPlanSelectionSheet()
        }
    }
}

private struct RunPlanRow: View {
    let plan: RunPlan

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.name)
                    .font(.headline)
                Text("Started \(plan.startDate.formatted(.dateTime.month(.abbreviated).day()))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TrainingProgress(done: plan.completedCount, total: plan.sessions.count, unit: "runs",
                                 next: plan.nextSession?.title, tint: .orange)
            }
            Spacer()
            if plan.isCompleted {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.title2)
            }
        }
        .padding(.vertical, 8)
    }
}

private struct RunPlanSelectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \CustomRunPlan.createdAt) private var customPlans: [CustomRunPlan]
    @State private var creating = false
    @State private var editing: CustomRunPlan?
    @State private var showingPlus = false
    private var plus = ForgePlus.shared

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(customPlans) { custom in
                        planRow(name: custom.name,
                                summary: custom.details.isEmpty ? nil : custom.details,
                                duration: "\(custom.weekCount) \(custom.weekCount == 1 ? "week" : "weeks") · \(custom.runsPerWeek) runs a week") {
                            context.insert(custom.createPlan())
                            dismiss()
                        }
                        .swipeActions {
                            Button("Delete", role: .destructive) { context.delete(custom) }
                            Button("Edit") {
                                if plus.isActive { editing = custom } else { showingPlus = true }
                            }
                            .tint(.blue)
                        }
                    }
                    Button {
                        if plus.isActive { creating = true } else { showingPlus = true }
                    } label: {
                        HStack {
                            Label("Create Running Plan", systemImage: plus.isActive ? "plus" : "lock")
                            if !plus.isActive {
                                Spacer()
                                PlusBadge()
                            }
                        }
                    }
                } header: {
                    Text("My Plans")
                } footer: {
                    if !customPlans.isEmpty {
                        Text("Swipe a plan to edit or delete it.")
                    }
                }

                Section("Plans") {
                    ForEach(RunPlanTemplate.all) { template in
                        planRow(name: template.name, summary: template.summary, duration: template.duration) {
                            context.insert(template.createPlan())
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Select a Running Plan")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $creating) {
                RunPlanEditorView(plan: nil)
            }
            .navigationDestination(item: $editing) { custom in
                RunPlanEditorView(plan: custom)
            }
            .navigationDestination(isPresented: $showingPlus) {
                ForgePlusView()
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func planRow(name: String, summary: String?, duration: String, onSelect: @escaping () -> Void) -> some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 4) {
                Text(name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                if let summary {
                    Text(summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(duration)
                    .font(.caption2)
                    .foregroundStyle(.blue)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Plan detail

// MARK: - Session sheet
