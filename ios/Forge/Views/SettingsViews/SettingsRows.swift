//
//  SettingsRows.swift
//  Forge
//

import SwiftUI
import SwiftData

// MARK: - Training Max Row Component
struct TrainingMaxRow: View {
    let title: String
    let icon: String
    @Binding var value: Double
    let unit: String
    @State private var textValue: String = ""
    @FocusState private var isFocused: Bool
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.red)
                .frame(width: 20)
            Text(title)
            Spacer()
            
            TextField("0", text: $textValue)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 80)
                .textFieldStyle(RoundedBorderTextFieldStyle())
                .focused($isFocused)
                .onAppear {
                    textValue = value == 0 ? "" : WeightConverter.format(value)
                }
                .onChange(of: textValue) { _, newValue in
                    // Only save what the user types. Filling the field with the (rounded) display
                    // value must not write back, or each lbs/kg switch nudges the stored max.
                    guard isFocused else { return }
                    if let doubleValue = Double(newValue) {
                        value = doubleValue
                    } else if newValue.isEmpty {
                        value = 0.0
                    }
                }
                .onSubmit {
                    if let doubleValue = Double(textValue) {
                        value = doubleValue
                    } else {
                        textValue = value == 0 ? "" : WeightConverter.format(value)
                    }
                }
            
            Text(unit)
                .foregroundColor(.secondary)
                .font(.caption)
                .frame(width: 25, alignment: .leading)
        }
    }
}

/// Forge Plus: every logged set as a CSV file.
struct ExportSection: View {
    @Query private var cycles: [Cycles]
    @State private var file: URL?
    @State private var showingPlus = false
    private var plus = ForgePlus.shared

    var body: some View {
        Section {
            if !plus.isActive {
                Button {
                    showingPlus = true
                } label: {
                    HStack {
                        Label("Export workouts (CSV)", systemImage: "square.and.arrow.up")
                        Spacer()
                        PlusBadge()
                    }
                }
                // On the row: a sheet on a List section doesn't present.
                .sheet(isPresented: $showingPlus) {
                    NavigationStack { ForgePlusView() }
                }
            } else if let file {
                ShareLink(item: file) {
                    Label("Export workouts (CSV)", systemImage: "square.and.arrow.up")
                }
            } else {
                Label("Preparing export…", systemImage: "square.and.arrow.up")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Your Data")
        } footer: {
            Text(plus.isActive
                 ? "Every set you've logged, with dates, weights, and reps. Opens in Numbers, Excel, or Google Sheets. Your workouts stay on this iPhone, so this is also a backup."
                 : "Export every set you've logged as a spreadsheet with Forge Plus.")
        }
        .task(id: cycles.count) {
            guard plus.isActive else { return }
            file = try? WorkoutExport.file(cycles)
        }
    }
}
