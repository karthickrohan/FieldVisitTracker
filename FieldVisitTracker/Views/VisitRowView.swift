import SwiftUI

struct VisitRowView: View {
    @ObservedObject var visit: Visit
    let online: Bool
    let retry: () -> Void

    private var badge: (String, Color) {
        switch visit.status {
        case .pending: ("clock", .orange)
        case .syncing: ("arrow.triangle.2.circlepath", .blue)
        case .synced: ("checkmark.circle.fill", .green)
        case .failed: ("exclamationmark.circle.fill", .red)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                Text(visit.shopName).font(.headline)
                Spacer()
                Text(visit.createdAt, style: .time).font(.caption).foregroundStyle(.secondary)
            }
            Text(visit.outcome).font(.subheadline.weight(.medium))
            if let notes = visit.notes { Text(notes).font(.subheadline).foregroundStyle(.secondary) }
            HStack {
                Label(visit.status.rawValue, systemImage: badge.0)
                    .font(.caption.bold()).foregroundStyle(badge.1)
                    .padding(.horizontal, 9).padding(.vertical, 5)
                    .background(badge.1.opacity(0.12), in: Capsule())
                Spacer()
                if visit.status == .failed || visit.status == .pending {
                    Button("Retry", action: retry).buttonStyle(.borderless).disabled(!online)
                }
            }
            if let message = visit.lastSyncError { Text(message).font(.caption).foregroundStyle(.secondary) }
        }.padding(.vertical, 8)
    }
}
