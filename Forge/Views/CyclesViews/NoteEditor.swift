//
//  NoteEditor.swift
//  Forge
//

import SwiftUI
import SwiftData

/// Forge Plus: a note on a lift, shown every time it comes up.
struct NoteEditor: View {
    @Environment(\.dismiss) private var dismiss
    let name: String
    @State var text: String
    let onSave: (String) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Seat at 4, left shoulder: go light…", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                } footer: {
                    Text("Shows every time \(name) comes up, in any cycle.")
                }
            }
            .navigationTitle("Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(text); dismiss() }.fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
