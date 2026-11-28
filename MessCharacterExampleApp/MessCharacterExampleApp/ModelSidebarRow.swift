import QuickLookThumbnailing
import SwiftUI

@MainActor
struct ModelSidebarRow: View {
    let item: LibraryModel
    let isOpening: Bool
    var onDelete: (() -> Void)?
    var deleteDisabled = false
    @State private var thumbnail: CGImage?
    @State private var confirmingDeletion = false
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if let thumbnail {
                    Image(decorative: thumbnail, scale: displayScale)
                        .resizable()
                        .scaledToFit()
                } else {
                    Image(systemName: "cube").foregroundStyle(.secondary)
                }
            }
            .frame(width: 48, height: 48)
            .overlay {
                if isOpening {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .controlSize(.small)
                        .padding(4)
                        .background(.regularMaterial, in: Circle())
                        .allowsHitTesting(false)
                }
            }
            .accessibilityHidden(true)
            Text(item.name)
                .lineLimit(2)
                .accessibilityValue(isOpening ? "Loading" : "")
            if let onDelete {
                Spacer(minLength: 0)
                Button("Delete \(item.name)", systemImage: "trash") { confirmingDeletion = true }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .disabled(deleteDisabled)
                    .alert("Move “\(item.name)” to Trash?", isPresented: $confirmingDeletion) {
                        Button("Cancel", role: .cancel) {}
                        Button("Move to Trash", role: .destructive, action: onDelete)
                    } message: {
                        Text("This removes the copy stored in the example app’s model library.")
                    }
            }
        }
        .task(id: item) {
            thumbnail = nil
            let image = await Self.preview(for: item.url, scale: displayScale)
            if !Task.isCancelled { thumbnail = image }
        }
    }

    static func preview(for url: URL, scale: CGFloat) async -> CGImage? {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let generator = QLThumbnailGenerator.shared
        let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 48, height: 48),
                                                   scale: scale, representationTypes: .thumbnail)
        let cancel: @MainActor @Sendable () -> Void = { generator.cancel(request) }
        return await withTaskCancellationHandler {
            guard !Task.isCancelled else { return nil }
            return await withCheckedContinuation { continuation in
                generator.generateBestRepresentation(for: request) { representation, _ in
                    continuation.resume(returning: representation?.cgImage)
                }
            }
        } onCancel: {
            Task { @MainActor in cancel() }
        }
    }
}
