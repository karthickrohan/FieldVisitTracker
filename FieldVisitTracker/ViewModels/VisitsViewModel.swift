import CoreData
import Combine
import Network

enum VisitFilter: String {
    case all = "Total", synced = "Synced", unsynced = "Unsynced"

    func includes(_ status: SyncStatus) -> Bool {
        switch self {
        case .all: true
        case .synced: status == .synced
        case .unsynced: status != .synced
        }
    }
}

@MainActor
final class VisitsViewModel: ObservableObject {
    @Published private(set) var selectedDay: Date = .now
    @Published var filter: VisitFilter = .all
    private var followsToday = true

    var filtered: [Visit] { visits.filter { filter.includes($0.status) } }
    var isToday: Bool { Calendar.current.isDateInToday(selectedDay) }

    func select(_ date: Date) {
        selectedDay = min(date, .now)
        followsToday = isToday
        filter = .all
        load()
    }

    func step(_ days: Int) {
        if let date = Calendar.current.date(byAdding: .day, value: days, to: selectedDay) {
            select(date)
        }
    }

    @Published var visits: [Visit] = []
    @Published var loading = true
    @Published var online: Bool?
    @Published var error: String?
    @Published var loadError: String?
    private var service: SyncService?
    private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            Task { @MainActor [weak self] in
                self?.connectivityChanged(connected)
            }
        }
        monitor.start(queue: DispatchQueue(label: "VisitConnectivity"))
    }

    init(service: SyncService) {
        self.service = service
        online = service.online
    }

    func connectivityChanged(_ connected: Bool) {
        guard online != connected else { return }
        online = connected
        service?.online = connected
        if connected { retryAll() }
    }

    nonisolated deinit { monitor.cancel() }

    func load() {
        defer { loading = false }
        do {
            let initial = service == nil
            if initial {
                let mode = ProcessInfo.processInfo.environment["VISIT_MOCK_MODE"] ?? ""
                service = SyncService(store: try VisitStore(),
                                      api: MockVisitAPI(mode: .init(rawValue: mode) ?? .success))
                service?.online = online == true
            }
            if followsToday || selectedDay > Date.now { selectedDay = .now }
            visits = try service?.store.visits(on: selectedDay) ?? []
            loadError = nil
            if initial { retryAll() }
        } catch { loadError = error.localizedDescription }
    }

    func add(_ form: LogVisitViewModel) throws {
        guard let service, form.valid, let outcome = form.outcome else {
            throw CocoaError(.validationMissingMandatoryProperty)
        }
        let visit = try service.store.insert(shop: form.name, outcome: outcome,
                                             notes: form.notes.trimmingCharacters(in: .whitespacesAndNewlines),
                                             photo: form.photo)
        select(.now)
        retry(visit)
    }

    func retryAll() {
        guard let service, service.online else { return }
        do {
            for visit in try service.store.outstanding() where visit.status != .syncing {
                retry(visit)
            }
        } catch { self.error = error.localizedDescription }
    }

    func retry(_ visit: Visit) {
        guard let service, service.online else { return }
        Task {
            do { try await service.sync(visit) }
            catch { self.error = error.localizedDescription }
            load()
        }
    }
}
