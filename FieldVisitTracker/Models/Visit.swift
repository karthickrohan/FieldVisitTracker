import CoreData

enum VisitOutcome: String, CaseIterable {
    case successful = "Successful"
    case followUp = "Follow-up required"
    case unsuccessful = "Unsuccessful"
}

enum SyncStatus: String {
    case pending = "Pending", syncing = "Syncing", synced = "Synced", failed = "Failed"
}

@objc(Visit)
final class Visit: NSManagedObject, Identifiable {
    @NSManaged var id: UUID
    @NSManaged var shopName: String
    @NSManaged var outcome: String
    @NSManaged var lastAttemptAt: Date?
    @NSManaged var syncedAt: Date?
    @NSManaged var photo: Data?
    @NSManaged var notes: String?
    @NSManaged var createdAt: Date
    @NSManaged var syncStatus: String
    @NSManaged var retryCount: Int64
    @NSManaged var lastSyncError: String?

    var status: SyncStatus {
        get { SyncStatus(rawValue: syncStatus) ?? .pending }
        set { syncStatus = newValue.rawValue }
    }
}
