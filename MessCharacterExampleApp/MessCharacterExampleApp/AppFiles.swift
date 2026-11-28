import Darwin
import Foundation
import OSLog

enum ModelKind: String, CaseIterable, Sendable {
    case rigged = "Rigged", animated = "Animated", scene = "Scenes"
}

enum PlayerExample: String, CaseIterable, Identifiable {
    case usdz = "USDZ Viewer"
    case swap = "MOCAP CHARACTER SWAP"
    case scene = "Motion Capture Scene"

    var id: Self { self }
    var modelKinds: [ModelKind] {
        switch self {
        case .usdz: ModelKind.allCases
        case .swap: [.rigged, .animated]
        case .scene: [.scene]
        }
    }
}

struct LibraryModel: Identifiable, Equatable, Sendable {
    let url: URL
    let shipped: Bool
    var modified: Date?
    var byteCount: Int?
    var id: URL { url }
    var name: String { url.deletingPathExtension().lastPathComponent }
}

actor AppFiles {
    static let shared = AppFiles()
    private static let importLogger = Logger(subsystem: "com.jvclabs.MessCharacterExampleApp", category: "Import")
    private let shipped: URL?
    private let logs: URL
    nonisolated let imported: URL
    init(shipped: URL? = Bundle.main.url(forResource: "PlayerExamples", withExtension: "bundle"),
         support: URL = URL.applicationSupportDirectory.appending(path: "MessCharacterExampleApp")) {
        self.shipped = shipped
        self.logs = support.appending(path: "Logs", directoryHint: .isDirectory)
        self.imported = support.appending(path: "Assets/Models", directoryHint: .isDirectory)
    }

    private var seeded = false
    private var shippedPaths: Set<URL> = []
    private var observers: [UUID: AsyncStream<Void>.Continuation] = [:]
    private var watches: [DispatchSourceFileSystemObject] = []

    private func prepare() throws {
        guard !seeded else { return }
        guard let shipped else { throw CocoaError(.fileNoSuchFile) }
        let fm = FileManager.default
        let stamps = imported.deletingLastPathComponent().appending(path: ".Installed Examples")
        try fm.createDirectory(at: stamps, withIntermediateDirectories: true)
        for category in ModelKind.allCases.map(\.rawValue) + ["Recordings"] {
            let isRecording = category == "Recordings"
            let folder = isRecording ? imported.deletingLastPathComponent().appending(path: category) : imported.appending(path: category)
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let sources = try fm.contentsOfDirectory(at: shipped.appending(path: category), includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
            for source in sources {
                let name = source.lastPathComponent
                let stamp = stamps.appending(path: category + "-" + name)
                let target = folder.appending(path: name)
                if !fm.fileExists(atPath: stamp.path) {
                    if !fm.fileExists(atPath: target.path) {
                        let stage = folder.appending(path: "." + UUID().uuidString)
                        defer { try? fm.removeItem(at: stage) }
                        try fm.copyItem(at: source, to: stage)
                        try fm.moveItem(at: stage, to: target)
                    }
                    try Data().write(to: stamp, options: .atomic)
                }
                shippedPaths.insert(target.standardizedFileURL)
            }
        }
        seeded = true
    }

    func changes() throws -> AsyncStream<Void> {
        try prepare()
        if watches.isEmpty {
            do {
                for folder in [imported] + ModelKind.allCases.map({ imported.appending(path: $0.rawValue) }) {
                    let fd = open(folder.path, O_EVTONLY)
                    guard fd >= 0 else { throw CocoaError(.fileReadNoPermission) }
                    let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .rename, .delete], queue: .global())
                    source.setEventHandler { @Sendable [weak self] in Task { await self?.notify() } }
                    source.setCancelHandler { @Sendable in Darwin.close(fd) }
                    watches.append(source)
                    source.resume()
                }
            } catch {
                watches.forEach { $0.cancel() }
                watches.removeAll()
                throw error
            }
        }
        let id = UUID()
        let (stream, observer) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        observers[id] = observer
        observer.onTermination = { _ in Task { await self.removeObserver(id) } }
        observer.yield(())
        return stream
    }

    private func notify() { for observer in observers.values { observer.yield(()) } }

    private func removeObserver(_ id: UUID) {
        observers.removeValue(forKey: id)
        if observers.isEmpty {
            watches.forEach { $0.cancel() }
            watches.removeAll()
        }
    }

    func models(for kinds: [ModelKind]) throws -> [LibraryModel] {
        try prepare()
        let folders = kinds.map { imported.appending(path: $0.rawValue) } + [imported]
        var result: [LibraryModel] = []
        for folder in folders {
            let urls = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey], options: .skipsHiddenFiles)
            for url in urls.sorted(by: { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending })
                where url.pathExtension.lowercased() == "usdz" {
                let values = try url.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey])
                if values.isRegularFile == true {
                    result.append(LibraryModel(url: url, shipped: shippedPaths.contains(url.standardizedFileURL),
                                               modified: values.contentModificationDate, byteCount: values.fileSize))
                }
            }
        }
        return result
    }

    func recordingURL() throws -> URL? {
        try prepare()
        let url = imported.deletingLastPathComponent().appending(path: "Recordings/frames.bin")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func trashModel(_ item: LibraryModel) throws {
        let folder = item.url.deletingLastPathComponent()
        let root = imported.resolvingSymlinksInPath()
        let expectedFolder = folder.standardizedFileURL.path == imported.standardizedFileURL.path
            ? root : root.appending(path: folder.lastPathComponent)
        guard !item.shipped,
              item.url.resolvingSymlinksInPath().path == expectedFolder.appending(path: item.url.lastPathComponent).path,
              try models(for: ModelKind.allCases).contains(item) else {
            throw CocoaError(.fileWriteNoPermission, userInfo: [NSURLErrorKey: item.url])
        }

        try FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
        notify()
    }

    func logImportFailure(_ error: Error, stage: String, viewer: PlayerExample?, url: URL? = nil) {
        let failure = error as NSError
        let viewerName = viewer?.rawValue ?? "automatic viewer selection"
        let summary = "\(stage) failed in \(viewerName) with \(failure.domain) code \(failure.code)."
        let path = url?.path ?? "unavailable"
        let details = String(describing: failure)
        Self.importLogger.error("\(summary, privacy: .public) File \(path, privacy: .private). \(details, privacy: .private)")

        do {
            try FileManager.default.createDirectory(at: logs, withIntermediateDirectories: true)
            let log = logs.appending(path: "Import.log")
            let fd = open(log.path, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, mode_t(S_IRUSR | S_IWUSR))
            guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
            let entry = "\(Date().ISO8601Format()) \(summary) File \(path). \(details)\n"
            try file.write(contentsOf: Data(entry.utf8))
            try file.close()
        } catch {
            let failure = error as NSError
            Self.importLogger.error("Could not append Import.log with \(failure.domain, privacy: .public) code \(failure.code, privacy: .public). \(String(describing: failure), privacy: .private)")
        }
    }

    func importModel(_ source: URL, kind: ModelKind) throws -> LibraryModel {
        let access = source.startAccessingSecurityScopedResource()
        defer { if access { source.stopAccessingSecurityScopedResource() } }
        let folder = imported.appending(path: kind.rawValue)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stage = folder.appending(path: "." + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: stage) }
        try FileManager.default.copyItem(at: source, to: stage)
        try Task.checkCancellation()
        var target = folder.appending(path: source.lastPathComponent)
        var count = 1
        while FileManager.default.fileExists(atPath: target.path) {
            count += 1
            target = folder.appending(path: source.deletingPathExtension().lastPathComponent + " (\(count)).usdz")
        }
        try FileManager.default.moveItem(at: stage, to: target)
        return LibraryModel(url: target, shipped: false)
    }
}
