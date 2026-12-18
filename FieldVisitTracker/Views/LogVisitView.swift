import SwiftUI

struct LogVisitView: View {
    @StateObject private var form = LogVisitViewModel()
    @Environment(\.dismiss) private var dismiss
    let save: (LogVisitViewModel) throws -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Shop") {
                    TextField("Shop name", text: $form.shop).textInputAutocapitalization(.words)
                    Picker("Outcome", selection: $form.outcome) {
                        Text("Select").tag(nil as VisitOutcome?)
                        ForEach(VisitOutcome.allCases, id: \.self) { item in
                            Text(item.rawValue).tag(Optional(item))
                        }
                    }
                }
                Section("Notes") {
                    TextField("Optional details", text: $form.notes, axis: .vertical).lineLimit(4...10)
                }
            }
            .navigationTitle("Log a Visit").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do { try save(form); dismiss() }
                        catch { form.error = error.localizedDescription }
                    }.disabled(!form.valid)
                }
            }
            .alert("Couldn’t save visit", isPresented: .init(get: { form.error != nil },
                                                              set: { _ in form.error = nil })) {
                Button("OK") {}
            } message: { Text(form.error ?? "") }
        }
    }
}
