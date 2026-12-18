import SwiftUI

struct LogVisitView: View {
    @StateObject private var form = LogVisitViewModel()
    @State private var loading = false
    @Environment(\.dismiss) private var dismiss
    let save: (LogVisitViewModel) throws -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Shop name") {
                    HStack {
                        Image(systemName: "storefront").foregroundStyle(.tint)
                        TextField("Enter shop name", text: $form.shop).textInputAutocapitalization(.words)
                    }
                }
                Section("Visit outcome") {
                    ForEach(VisitOutcome.allCases, id: \.self) { outcome in
                        Button {
                            form.outcome = outcome
                        } label: {
                            HStack {
                                Label(outcome.rawValue, systemImage: outcome.icon)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: form.outcome == outcome ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(form.outcome == outcome ? Color.accentColor : Color.secondary)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain)
                            .accessibilityAddTraits(form.outcome == outcome ? .isSelected : [])
                    }
                }
                ShopPhoto(photo: $form.photo, loading: $loading)
                Section("Notes · Optional") {
                    TextField("Add details or next steps", text: $form.notes, axis: .vertical).lineLimit(2...10)
                }
            }
            .navigationTitle("Log a Visit").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    do { try save(form); dismiss() }
                    catch { form.error = error.localizedDescription }
                } label: {
                    Label("Save visit", systemImage: "checkmark").font(.headline).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).controlSize(.large).disabled(!form.valid || loading)
                .padding().background(.regularMaterial)
            }
            .alert("Couldn’t save visit", isPresented: .init(get: { form.error != nil },
                                                              set: { _ in form.error = nil })) {
                Button("OK") {}
            } message: { Text(form.error ?? "") }
        }
    }
}

extension VisitOutcome {
    var icon: String {
        switch self {
        case .successful: "checkmark.seal"
        case .followUp: "calendar.badge.clock"
        case .unsuccessful: "xmark.circle"
        }
    }
}
