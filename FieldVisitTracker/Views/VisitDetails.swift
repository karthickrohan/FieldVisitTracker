import SwiftUI

struct VisitDetails: View {
    @ObservedObject var visit: Visit
    @ObservedObject var model: VisitsViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let data = visit.photo, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFit()
                            .frame(maxWidth: .infinity).accessibilityLabel("Shop photo")
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(visit.shopName).font(.title2.bold())
                        Label(visit.outcome, systemImage: VisitOutcome(rawValue: visit.outcome)?.icon ?? "storefront")
                            .foregroundStyle(.tint)
                        Text(visit.createdAt.formatted(date: .long, time: .shortened))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }.padding(.vertical, 6)
                }
                Section("Notes") { Text(visit.notes ?? "No notes") }
                Section("Sync details") {
                    LabeledContent("Status", value: visit.status.rawValue)
                    LabeledContent("Last attempt", value: stamp(visit.lastAttemptAt))
                    LabeledContent("Last synced", value: stamp(visit.syncedAt))
                    LabeledContent("Failed attempts", value: String(visit.retryCount))
                    if let message = visit.lastSyncError {
                        Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                    }
                    if visit.status == .failed || visit.status == .pending {
                        Button("Retry sync", systemImage: "arrow.clockwise") { model.retry(visit) }
                            .disabled(model.online != true)
                        if model.online == false { Text("Will retry when online.").foregroundStyle(.secondary) }
                    }
                }
            }
            .navigationTitle("Visit Details").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private func stamp(_ date: Date?) -> String {
        date?.formatted(date: .abbreviated, time: .standard) ?? "—"
    }
}
