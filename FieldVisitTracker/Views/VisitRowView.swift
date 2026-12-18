import SwiftUI

struct VisitRowView: View {
    @ObservedObject var visit: Visit
    @State private var preview = false
    let open: () -> Void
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
        HStack(alignment: .top, spacing: 12) {
            if let data = visit.photo, let image = UIImage(data: data) {
                Button { preview = true } label: {
                    Image(uiImage: image).resizable().scaledToFill().frame(width: 64, height: 74)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain).accessibilityLabel("View shop photo")
                .sheet(isPresented: $preview) {
                    NavigationStack {
                        Image(uiImage: image).resizable().scaledToFit()
                            .navigationTitle(visit.shopName).navigationBarTitleDisplayMode(.inline)
                            .toolbar { Button("Done") { preview = false } }
                    }
                }
            } else {
                Image(systemName: "storefront.fill").font(.title3).foregroundStyle(.tint)
                    .frame(width: 48, height: 48)
                    .background(.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            }
            VStack(alignment: .leading, spacing: 4) {
                Button(action: open) {
                    HStack {
                        details
                        Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityHint("Shows visit and sync details")
                if visit.status == .failed || visit.status == .pending {
                    Button("Retry", action: retry).buttonStyle(.borderless).disabled(!online)
                }
            }
        }.padding(.vertical, 6)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                Text(visit.shopName).font(.headline)
                Spacer()
                Text(visit.createdAt, style: .time).font(.caption).foregroundStyle(.secondary)
            }
            Label(visit.outcome, systemImage: VisitOutcome(rawValue: visit.outcome)?.icon ?? "circle").font(.subheadline.weight(.medium))
            if let notes = visit.notes { Text(notes).font(.subheadline).foregroundStyle(.secondary) }
            HStack {
                Label(visit.status.rawValue, systemImage: badge.0)
                    .font(.caption.bold()).foregroundStyle(badge.1)
                    .padding(.horizontal, 9).padding(.vertical, 5)
                    .background(badge.1.opacity(0.12), in: Capsule())
            }
            if let message = visit.lastSyncError { Text(message).font(.caption).foregroundStyle(.secondary) }
        }
    }
}
