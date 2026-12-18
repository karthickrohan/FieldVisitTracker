import XCTest
import CoreData
@testable import FieldVisitTracker

@MainActor
final class VisitTests: XCTestCase {
    func testLocalStoreAndTodayFilter() throws {
        let store = try VisitStore(inMemory: true)
        let first = try store.insert(shop: "A", outcome: .successful, notes: "Paid")
        let old = try store.insert(shop: "B", outcome: .followUp, notes: "", date: .distantPast)
        XCTAssertNotEqual(first.id, old.id)
        first.managedObjectContext?.refresh(first, mergeChanges: false)
        XCTAssertEqual(try store.today().first?.notes, "Paid")
        XCTAssertEqual(try store.today().count, 1)
        XCTAssertEqual(try store.outstanding().count, 2)
    }

    func testRestartRecovery() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("Visits.sqlite")
        let id = try autoreleasepool {
            let store = try VisitStore(url: url)
            let visit = try store.insert(shop: "A", outcome: .successful, notes: "")
            visit.status = .syncing
            try store.save()
            return visit.id
        }
        let reopened = try VisitStore(url: url)
        let visit = try XCTUnwrap(reopened.outstanding().first)
        XCTAssertEqual(visit.id, id)
        XCTAssertEqual(visit.status, .pending)
    }

    func testOfflineFailureAndRetry() async throws {
        let store = try VisitStore(inMemory: true)
        let visit = try store.insert(shop: "A", outcome: .successful, notes: "")
        let service = SyncService(store: store, api: MockVisitAPI(mode: .failFirst, delay: .zero))
        try await service.sync(visit)
        XCTAssertEqual(visit.status, .pending)
        service.online = true
        try await service.sync(visit)
        XCTAssertEqual(visit.status, .failed)
        XCTAssertEqual(visit.retryCount, 1)
        XCTAssertEqual(try store.today().count, 1)
        try await service.sync(visit)
        XCTAssertEqual(visit.status, .synced)
        XCTAssertNil(visit.lastSyncError)
    }

    func testSuccessAndDuplicatePrevention() async throws {
        let store = try VisitStore(inMemory: true)
        let visit = try store.insert(shop: "A", outcome: .successful, notes: "")
        let api = CountingAPI()
        let service = SyncService(store: store, api: api)
        service.online = true
        let first = Task { try await service.sync(visit) }
        while api.calls == 0 { await Task.yield() }
        XCTAssertEqual(visit.status, .syncing)
        try await service.sync(visit)
        api.resume?()
        try await first.value
        try await service.sync(visit)
        XCTAssertEqual(visit.status, .synced)
        XCTAssertEqual(api.calls, 1)
    }

    func testValidation() {
        let form = LogVisitViewModel()
        form.shop = " Shop "
        XCTAssertFalse(form.valid)
        form.outcome = .successful
        XCTAssertTrue(form.valid)
        XCTAssertEqual(form.name, "Shop")
        form.shop = "  "
        XCTAssertFalse(form.valid)
    }
}

@MainActor
private final class CountingAPI: VisitAPI {
    var calls = 0
    var resume: (() -> Void)?
    func upload(_ payload: VisitPayload) async throws {
        calls += 1
        if calls == 1 {
            await withCheckedContinuation { continuation in
                resume = { continuation.resume() }
            }
        }
    }
}
