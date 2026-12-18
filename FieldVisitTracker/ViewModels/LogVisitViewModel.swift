import Foundation
import Combine

@MainActor
final class LogVisitViewModel: ObservableObject {
    // Avoid isolated teardown outside a Swift task on older deployment targets.
    nonisolated deinit {}

    @Published var photo: Data?
    @Published var shop = ""
    @Published var outcome: VisitOutcome?
    @Published var notes = ""
    @Published var error: String?
    var name: String { shop.trimmingCharacters(in: .whitespacesAndNewlines) }
    var valid: Bool { !name.isEmpty && outcome != nil }
}
