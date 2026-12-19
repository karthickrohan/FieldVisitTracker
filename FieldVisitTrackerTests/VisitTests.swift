import XCTest
import UIKit
import CoreData
@testable import FieldVisitTracker

@MainActor
final class VisitTests: XCTestCase {
    func testReconnectRetriesOncePerTransition() async throws {
        let store = try VisitStore(inMemory: true)
        let api = MockVisitAPI(mode: .failFirst, delay: .zero)
        let model = VisitsViewModel(service: SyncService(store: store, api: api))
        let form = LogVisitViewModel()
        form.shop = "Market"
        form.outcome = .successful
        try model.add(form)
        let row = try XCTUnwrap(model.visits.first)
        XCTAssertEqual(row.status, .pending)
        XCTAssertNil(row.lastAttemptAt)
        model.connectivityChanged(true)
        try await waitForStatus(.failed, on: row)
        model.connectivityChanged(true)
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(row.status, .failed)
        model.connectivityChanged(false)
        model.connectivityChanged(true)
        try await waitForStatus(.synced, on: row)
        XCTAssertEqual(row.retryCount, 1)
        XCTAssertEqual(try store.today().count, 1)
    }

    private func waitForStatus(_ status: SyncStatus, on row: Visit) async throws {
        for _ in 0..<100 {
            if row.status == status { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Timed out waiting for visit status " + status.rawValue)
    }

    func testSelectedDayBoundaries() throws {
        let store = try VisitStore(inMemory: true)
        let start = Calendar.current.startOfDay(for: .now)
        let yesterday = start.addingTimeInterval(-1)
        let previous = try store.insert(shop: "Last", outcome: .successful, notes: "", date: yesterday)
        let first = try store.insert(shop: "First", outcome: .successful, notes: "", date: start)
        XCTAssertEqual(try store.visits(on: yesterday).map { $0.id }, [previous.id])
        XCTAssertEqual(try store.visits(on: start).map { $0.id }, [first.id])
    }

    func testSummaryFilters() {
        for status in [SyncStatus.pending, .syncing, .synced, .failed] {
            XCTAssertTrue(VisitFilter.all.includes(status))
            XCTAssertEqual(VisitFilter.synced.includes(status), status == .synced)
            XCTAssertEqual(VisitFilter.unsynced.includes(status), status != .synced)
        }
    }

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

    func testPhotoCompressionAndPersistence() throws {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 1500, height: 750)).image { ctx in
            UIColor.systemTeal.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 1500, height: 750))
        }
        let data = try XCTUnwrap(ShopPhoto.jpeg(image))
        XCTAssertEqual(UIImage(data: data)?.size.width, 1280)
        let store = try VisitStore(inMemory: true)
        let visit = try store.insert(shop: "Store", outcome: .successful, notes: "", photo: data)
        visit.managedObjectContext?.refresh(visit, mergeChanges: false)
        XCTAssertEqual(try store.today().first?.photo, data)
    }

    func testUpgradeKeepsVisitsWithoutPhotos() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("Legacy.sqlite")
        let id = UUID()
        try autoreleasepool {
            let modelURL = try XCTUnwrap(Bundle.main.url(forResource: "FieldVisitTracker",
                withExtension: "mom", subdirectory: "FieldVisitTracker.momd"))
            let model = try XCTUnwrap(NSManagedObjectModel(contentsOf: modelURL))
            let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
            let sqlite = try coordinator.addPersistentStore(type: .sqlite, at: url)
            let context = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
            context.persistentStoreCoordinator = coordinator
            let old = NSEntityDescription.insertNewObject(forEntityName: "Visit", into: context)
            old.setValue(id, forKey: "id")
            old.setValue("Original shop", forKey: "shopName")
            old.setValue("Successful", forKey: "outcome")
            old.setValue(Date.now, forKey: "createdAt")
            try context.save()
            try coordinator.remove(sqlite)
        }
        let upgraded = try VisitStore(url: url)
        let row = try XCTUnwrap(upgraded.today().first)
        XCTAssertEqual(row.id, id)
        XCTAssertEqual(row.shopName, "Original shop")
        XCTAssertNil(row.photo)
    }

    func testRestartRecovery() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("Visits.sqlite")
        let id = try autoreleasepool {
            let store = try VisitStore(url: url)
            let visit = try store.insert(shop: "A", outcome: .successful, notes: "")
            visit.photo = Data([1, 2, 3])
            visit.status = .syncing
            try store.save()
            return visit.id
        }
        let reopened = try VisitStore(url: url)
        let visit = try XCTUnwrap(reopened.outstanding().first)
        XCTAssertEqual(visit.id, id)
        XCTAssertEqual(visit.photo, Data([1, 2, 3]))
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
        XCTAssertNotNil(visit.lastAttemptAt)
        XCTAssertNil(visit.syncedAt)
        XCTAssertEqual(try store.today().count, 1)
        try await service.sync(visit)
        XCTAssertEqual(visit.status, .synced)
        XCTAssertNil(visit.lastSyncError)
        XCTAssertNotNil(visit.syncedAt)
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
