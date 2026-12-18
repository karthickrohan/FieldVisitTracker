import Foundation

struct VisitPayload {
    let id: UUID
    let shop: String
    let outcome: String
    let notes: String?
    let date: Date
    let photo: Data?
    let failures: Int64
}

@MainActor
protocol VisitAPI {
    func upload(_ payload: VisitPayload) async throws
}

struct MockVisitAPI: VisitAPI {
    enum Mode: String { case success, failFirst, failure }
    var mode: Mode = .success
    var delay: Duration = .seconds(1)

    func upload(_ payload: VisitPayload) async throws {
        try await Task.sleep(for: delay)
        if mode == .failure || (mode == .failFirst && payload.failures == 0) {
            throw URLError(.cannotConnectToHost)
        }
    }
}

@MainActor
final class SyncService {
    // Avoid isolated teardown outside a Swift task on older deployment targets.
    nonisolated deinit {}

    let store: VisitStore
    private let api: any VisitAPI
    var online = false

    init(store: VisitStore, api: any VisitAPI) {
        self.store = store
        self.api = api
    }

    func sync(_ visit: Visit) async throws {
        // Claim the visit on the main actor before the first suspension.
        guard online, visit.status == .pending || visit.status == .failed else { return }
        visit.status = .syncing
        visit.lastAttemptAt = .now
        visit.lastSyncError = nil
        try store.save()
        do {
            try await api.upload(VisitPayload(id: visit.id, shop: visit.shopName,
                                              outcome: visit.outcome, notes: visit.notes,
                                              date: visit.createdAt, photo: visit.photo, failures: visit.retryCount))
            visit.status = .synced
            visit.syncedAt = .now
        } catch is CancellationError {
            visit.status = .pending
        } catch {
            visit.status = .failed
            visit.retryCount += 1
            visit.lastSyncError = error.localizedDescription
        }
        do { try store.save() }
        catch {
            // Rollback restored the persisted claim. Allow another attempt in this session.
            visit.status = .pending
            throw error
        }
    }
}
