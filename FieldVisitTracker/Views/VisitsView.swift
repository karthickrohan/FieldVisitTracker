import SwiftUI

struct VisitsView: View {
    @StateObject private var model = VisitsViewModel()
    @State private var adding = false
    @State private var selected: Visit?
    @State private var calendarOpen = false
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
                    if model.filtered.isEmpty {
                        ContentUnavailableView {
                            Label(model.visits.isEmpty ? "No visits on this day" : "No matching visits", systemImage: "storefront")
                        } actions: {
                            if model.filter != .all {
                                Button("Show all visits") { model.filter = .all }
                            } else if model.isToday {
                                Button("Add Visit") { adding = true }.buttonStyle(.borderedProminent)
                            } else {
                                Button("Back to today") { model.select(.now) }
                            }
                        }
                    } else {
                        List(model.filtered) { visit in
                            VisitRowView(visit: visit, open: { selected = visit }, online: model.online == true) {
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
            .navigationTitle(model.isToday ? "Today’s Visits" : "Visit History")
            .toolbar {
                if !model.isToday {
                    Button("Today") { model.select(.now) }
                }
                Button("Add Visit", systemImage: "plus") { adding = true }
                    .disabled(model.loading || model.loadError != nil)
            }
            .sheet(isPresented: $adding) { LogVisitView(save: model.add) }
            .sheet(item: $selected) { visit in
                VisitDetails(visit: visit, model: model)
            }
            .sheet(isPresented: $calendarOpen) {
                NavigationStack {
                    DatePicker("Visit date", selection: Binding(get: { model.selectedDay }, set: {
                        model.select($0)
                        calendarOpen = false
                    }), in: ...Date.now, displayedComponents: .date)
                    .datePickerStyle(.graphical).padding()
                    .navigationTitle("Visit date").navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("Done") { calendarOpen = false } }
                }.presentationDetents([.medium, .large])
            }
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
                Button("Previous day", systemImage: "chevron.left") { model.step(-1) }
                    .labelStyle(.iconOnly).frame(minWidth: 36)
                Spacer()
                Button { calendarOpen = true } label: {
                    Label(model.selectedDay.formatted(date: .abbreviated, time: .omitted),
                          systemImage: "calendar").font(.headline)
                }
                Spacer()
                Button("Next day", systemImage: "chevron.right") { model.step(1) }
                    .labelStyle(.iconOnly).frame(minWidth: 36).disabled(model.isToday)
            }
            HStack {
                metric(.all, model.visits.count, .white)
                metric(.synced, synced, .mint)
                metric(.unsynced, model.visits.count - synced, Color(red: 1, green: 0.84, blue: 0.54))
            }
            ProgressView(value: Double(synced), total: Double(max(model.visits.count, 1)))
                .tint(.mint).accessibilityLabel("Visits synced")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .padding(14)
        .background(LinearGradient(colors: [Color(red: 0.05, green: 0.18, blue: 0.25),
                                            Color(red: 0.01, green: 0.36, blue: 0.36)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 22))
        .padding(.horizontal, 20).padding(.vertical, 12)
    }

    private func metric(_ filter: VisitFilter, _ count: Int, _ color: Color) -> some View {
        Button { model.filter = filter } label: {
            VStack(spacing: 2) {
                Text(count, format: .number).font(.title.bold()).foregroundStyle(color)
                Text(filter.rawValue).font(.subheadline)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 6)
            .background(.white.opacity(model.filter == filter ? 0.18 : 0), in: RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
        }.accessibilityAddTraits(model.filter == filter ? .isSelected : [])
    }
}
