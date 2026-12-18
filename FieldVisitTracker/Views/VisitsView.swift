import SwiftUI

struct VisitsView: View {
    @StateObject private var model = VisitsViewModel()
    @State private var adding = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if model.online == false {
                    Label("Offline · Visits will sync when connected", systemImage: "wifi.slash")
                        .font(.footnote).padding(10).frame(maxWidth: .infinity)
                        .background(.orange.opacity(0.14))
                }
                if model.loading {
                    ProgressView("Loading visits…").frame(maxHeight: .infinity)
                } else if let message = model.loadError {
                    ContentUnavailableView {
                        Label("Unable to load visits", systemImage: "exclamationmark.triangle")
                    } description: { Text(message) } actions: {
                        Button("Try Again", action: model.load)
                    }
                } else {
                    summary
                    if model.visits.isEmpty {
                        ContentUnavailableView {
                            Label("No visits today", systemImage: "storefront")
                        } description: { Text("Log your first shop visit to get started.") } actions: {
                            Button("Add Visit") { adding = true }.buttonStyle(.borderedProminent)
                        }
                    } else {
                        List(model.visits) { visit in
                            VisitRowView(visit: visit, online: model.online == true) {
                                model.retry(visit)
                            }
                        }
                        .listStyle(.plain)
                        .refreshable { model.load(); model.retryAll() }
                    }
                }
            }
            .navigationTitle("Today’s Visits")
            .toolbar {
                Button("Add Visit", systemImage: "plus") { adding = true }
                    .disabled(model.loading || model.loadError != nil)
            }
            .sheet(isPresented: $adding) { LogVisitView(save: model.add) }
            .task { model.load() }
            .onChange(of: phase) { _, value in if value == .active { model.load() } }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in model.load() }
            .alert("Storage error", isPresented: .init(get: { model.error != nil },
                                                       set: { _ in model.error = nil })) {
                Button("OK") {}
            } message: { Text(model.error ?? "") }
        }
    }

    private var summary: some View {
        let synced = model.visits.filter { $0.status == .synced }.count
        return HStack {
            metric("Total", model.visits.count, .primary)
            metric("Synced", synced, .green)
            metric("Unsynced", model.visits.count - synced, .orange)
        }
        .padding(.vertical, 16)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        .padding()
    }

    private func metric(_ title: String, _ count: Int, _ color: Color) -> some View {
        VStack {
            Text(count, format: .number).font(.title2.bold()).foregroundStyle(color)
            Text(title).font(.subheadline).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
}
