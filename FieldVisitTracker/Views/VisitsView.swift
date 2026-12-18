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
                        .listStyle(.insetGrouped)
                        .contentMargins(.top, 0, for: .scrollContent)
                        .refreshable { model.load(); model.retryAll() }
                    }
                }
            }
            .background(Color(.systemGroupedBackground))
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
        }.tint(Color(red: 0.03, green: 0.52, blue: 0.49))
    }

    private var summary: some View {
        let synced = model.visits.filter { $0.status == .synced }.count
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(Date.now.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()),
                      systemImage: "calendar").font(.subheadline.weight(.medium))
                Spacer()
                if model.online == true {
                    Label("Online", systemImage: "wifi").font(.caption)
                }
            }
            HStack {
                metric("Total", model.visits.count, .white)
                metric("Synced", synced, .mint)
                metric("Unsynced", model.visits.count - synced, Color(red: 1, green: 0.84, blue: 0.54))
            }
            ProgressView(value: Double(synced), total: Double(max(model.visits.count, 1)))
                .tint(.mint).accessibilityLabel("Visits synced")
        }
        .foregroundStyle(.white)
        .padding(18)
        .background(LinearGradient(colors: [Color(red: 0.05, green: 0.18, blue: 0.25),
                                            Color(red: 0.01, green: 0.36, blue: 0.36)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 22))
        .padding(.horizontal, 20).padding(.vertical, 12)
    }

    private func metric(_ title: String, _ count: Int, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(count, format: .number).font(.title.bold()).foregroundStyle(color)
            Text(title).font(.subheadline)
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}
