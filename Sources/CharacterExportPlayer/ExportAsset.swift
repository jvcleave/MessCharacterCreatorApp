import Foundation
import MessUSDZImportKit
import simd

/// Identity is scoped to an open export. The path identifies a USD mesh even when labels repeat.
public struct ExportPart: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
}

public enum ExportPlayerError: LocalizedError {
    case invalid(String)
    public var errorDescription: String? {
        switch self {
        case .invalid(let message): message
        }
    }
}

struct ExportAsset: Sendable {
    let name: String
    let parts: [ExportPart]
    let camera: USDZCamera?
    let mappedSkeleton: USDZSkeleton?
    let captureScene: CaptureScene?
    let regionColors: RegionColorsGeometry?

    @concurrent static func read(_ url: URL) async throws -> Self {
        let importer = USDZImporter(fileAccess: ExportFileAccess(), limits: .maps)
        let name: String
        let parts: [ExportPart]
        let camera: USDZCamera?
        let mappedSkeleton: USDZSkeleton?
        let regionColors: RegionColorsGeometry?
        // Release the decoded meshes before reading the capture stage text.
        do {
            let result = try await importer.importFile(url, loadTextureImages: false, includeMappedSkeletons: true, includeCameras: true)
            try Task.checkCancellation()
            name = result.defaultPrimDisplayName ?? url.deletingPathExtension().lastPathComponent
            parts = result.nodes.filter { !$0.parts.isEmpty }.map { ExportPart(id: $0.sourcePath, name: $0.name) }
            guard !parts.isEmpty else { throw ExportPlayerError.invalid("The export has no readable mesh parts.") }
            camera = result.cameras.first { $0.path == "/Human/SourceCamera" || $0.path == "/MocapScene/SourceCamera" }
            mappedSkeleton = result.skeletons["/Human/Rig"]
            regionColors = try RegionColorsGeometry.read(result)
        }
        let captureScene: CaptureScene? = if parts.contains(where: { $0.id.hasPrefix("/MocapScene/") }) {
            try await CaptureScene.read(url, parts: parts)
        } else {
            nil
        }
        return ExportAsset(
            name: name,
            parts: parts,
            camera: camera,
            mappedSkeleton: mappedSkeleton,
            captureScene: captureScene,
            regionColors: regionColors
        )
    }
}

private struct ExportFileAccess: USDZFileAccess {
    @concurrent func readData(_ url: URL, maximumBytes: Int) async throws -> Data {
        try Task.checkCancellation()
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard values.isRegularFile == true, let size = values.fileSize, size > 0, size <= maximumBytes else {
            throw ExportPlayerError.invalid("Choose a nonempty USDZ file within the reader’s size limit.")
        }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        guard let data = try file.read(upToCount: size + 1), data.count == size else {
            throw ExportPlayerError.invalid("The export changed while it was being read.")
        }
        return data
    }

    @concurrent func withTemporaryDirectory<Result: Sendable>(
        _ operation: @Sendable (URL) async throws -> Result
    ) async throws -> Result {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        return try await operation(directory)
    }
}
