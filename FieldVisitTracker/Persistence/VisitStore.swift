import CoreData

@MainActor
final class VisitStore {
    // Avoid isolated teardown outside a Swift task on older deployment targets.
    nonisolated deinit {}

    private let container = NSPersistentContainer(name: "FieldVisitTracker")
    private var context: NSManagedObjectContext { container.viewContext }

    init(inMemory: Bool = false, url: URL? = nil) throws {
        let description = container.persistentStoreDescriptions[0]
        if inMemory { description.type = NSInMemoryStoreType }
        if let url { description.url = url }
        description.shouldAddStoreAsynchronously = false
        var failure: Error?
        container.loadPersistentStores { _, error in failure = error }
        if let failure { throw failure }

        for visit in try outstanding() where visit.status == .syncing {
            visit.status = .pending
        }
        try save()
    }

    func save() throws {
        do { try context.save() }
        catch {
            context.rollback()
            throw error
        }
    }

    @discardableResult
    func insert(shop: String, outcome: VisitOutcome, notes: String, photo: Data? = nil, date: Date = .now) throws -> Visit {
        guard let entity = container.managedObjectModel.entitiesByName["Visit"] else {
            throw CocoaError(.persistentStoreInvalidType)
        }
        let visit = Visit(entity: entity, insertInto: context)
        visit.id = UUID()
        visit.shopName = shop
        visit.outcome = outcome.rawValue
        visit.notes = notes.isEmpty ? nil : notes
        visit.createdAt = date
        visit.photo = photo
        visit.status = .pending
        try save()
        return visit
    }

    func today() throws -> [Visit] { try visits(on: .now) }

    func visits(on date: Date) throws -> [Visit] {
        let day = Calendar.current.dateInterval(of: .day, for: date)!
        return try fetch(NSPredicate(format: "createdAt >= %@ AND createdAt < %@",
                                     day.start as NSDate, day.end as NSDate))
    }

    func outstanding() throws -> [Visit] {
        try fetch(NSPredicate(format: "syncStatus != %@", SyncStatus.synced.rawValue))
    }

    private func fetch(_ predicate: NSPredicate) throws -> [Visit] {
        let request = NSFetchRequest<Visit>(entityName: "Visit")
        request.predicate = predicate
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]
        return try context.fetch(request)
    }
}
