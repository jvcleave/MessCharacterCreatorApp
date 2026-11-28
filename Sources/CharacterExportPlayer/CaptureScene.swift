import Foundation
import MessUSDNative
import MessUSDZImportKit
import ZIPFoundation

/// Slot numbers identify the producer's confidence-ranked or tracked bodies.
public struct CaptureSlot: Identifiable, Sendable {
    public let id: String
    public let number: Int
    public let parts: [ExportPart]
    let confidence: [Float?]
}

public struct CaptureScene: Sendable {
    public let frameRate: Double
    public let frameCount: Int
    public let slots: [CaptureSlot]
    public var duration: Double { Double(frameCount - 1) / frameRate }
    let audio: Data?

    public func frame(at seconds: Double) -> Int {
        guard seconds.isFinite else { return 0 }
        return min(frameCount - 1, Int(floor(min(max(0, seconds), duration) * frameRate + 1e-8)))
    }

    /// The confidence is absent exactly when the slot has no detection.
    public func confidence(of slotID: String, at seconds: Double) -> Float? {
        slots.first { $0.id == slotID }?.confidence[frame(at: seconds)]
    }

    func visibleSlotIDs(at frame: Int, confidenceCutoff: Float, bodyLimit: Int) -> Set<String> {
        // The producer already orders detector slots by confidence within each frame.
        Set(slots.lazy.filter { slot in
            guard let confidence = slot.confidence[frame] else { return false }
            return confidenceCutoff == 0 || confidence > confidenceCutoff
        }.prefix(bodyLimit).map(\.id))
    }

    // The pinned OpenUSD bridge composes both ASCII and binary layers in process.
    // Read its canonical layer text because USDZImportResult does not expose custom scores.
    static func read(_ url: URL, parts: [ExportPart]) throws -> CaptureScene {
        let roots = [Bundle.main.resourceURL, Bundle.main.bundleURL, Bundle.main.executableURL?.deletingLastPathComponent()]
        let loaded = Bundle.allBundles.filter { $0.bundleURL.lastPathComponent == "MessUSDZImportKit_MessUSDZImportKit.bundle" }
        let adjacent = roots.compactMap { $0?.appendingPathComponent("MessUSDZImportKit_MessUSDZImportKit.bundle") }
            .compactMap { Bundle(url: $0) }
        let resources = (loaded + adjacent).compactMap { $0.url(forResource: "USDResources", withExtension: nil) }.first
        guard let resources else { throw ExportPlayerError.invalid("The bundled OpenUSD schema resources are missing.") }
        let result = MUSDFlatten(url.path, resources.path, USDZImportLimits.maps.maximumStageBytes)
        defer { MUSDRelease(result) }
        if let error = result.error { throw ExportPlayerError.invalid(String(cString: error)) }
        guard let bytes = result.data else { throw ExportPlayerError.invalid("The capture scene has no composed layer.") }
        var reader = CaptureSceneReader()
        try reader.read(UnsafeBufferPointer(start: bytes, count: result.size))
        let slots = try reader.slots(parts: parts)
        var audio: Data?
        if reader.hasAudio {
            let archive = try Archive(url: url, accessMode: .read)
            guard let entry = archive["audio/Source.m4a"], entry.type == .file,
                  entry.uncompressedSize > 0, entry.uncompressedSize <= USDZImportLimits.maps.maximumSourceBytes else {
                throw ExportPlayerError.invalid("The scene’s packaged audio/Source.m4a is missing or exceeds the size limit.")
            }
            var data = Data()
            let crc = try archive.extract(entry) { chunk in
                try Task.checkCancellation()
                data.append(chunk)
            }
            guard crc == entry.checksum else { throw ExportPlayerError.invalid("The scene audio is damaged.") }
            audio = data
        }
        return CaptureScene(frameRate: reader.rate, frameCount: reader.end + 1, slots: slots, audio: audio)
    }
}

/// Reads the small set of fields emitted by Creator from OpenUSD's canonical output.
/// Skips bulk mesh and animation lines without constructing Swift strings for them.
struct CaptureSceneReader {
    private struct Slot {
        var number = 0
        var present: [Bool] = []
        var confidence: [Float?] = []
    }

    private enum Samples { case presence, confidence }
    private var bodies: [String: Slot] = [:]
    private var version = 0
    private var root = false
    private var slot: String?
    private var sourceAudio = false
    private var audioFile = false
    private(set) var hasAudio = false
    private var samples: Samples?
    private(set) var end = -1
    private var start = -1
    private(set) var rate: Double = 0

    mutating func read(_ bytes: UnsafeBufferPointer<UInt8>) throws {
        guard var line = bytes.baseAddress else { throw invalid() }
        let limit = line + bytes.count
        var triple: UInt8?
        while line < limit {
            try Task.checkCancellation()
            let count = limit - line
            let next = memchr(line, 10, count)?.assumingMemoryBound(to: UInt8.self)
            let length = next.map { UnsafePointer($0) - line } ?? count
            // A multiline authored string may itself contain text that looks like a prim or score.
            let wasQuoted = triple != nil
            Self.scanQuotes(in: line, count: length, multiline: &triple)
            if !wasQuoted, triple == nil, length <= 2048 {
                try consume(String(decoding: UnsafeBufferPointer(start: line, count: length), as: UTF8.self))
            }
            line += length
            if line < limit { line += 1 }
        }
        guard triple == nil, (1...2).contains(version), start == 0, (1..<10_000_000).contains(end),
              rate.isFinite, rate > 0, rate <= 1000, !bodies.isEmpty else { throw invalid() }
        if hasAudio, !audioFile { throw ExportPlayerError.invalid("The scene needs its packaged audio/Source.m4a reference.") }
    }

    // OpenUSD can quote arbitrary authored strings with either triple delimiter.
    private static func scanQuotes(in line: UnsafePointer<UInt8>, count: Int, multiline: inout UInt8?) {
        guard memchr(line, 34, count) != nil || memchr(line, 39, count) != nil else { return }
        var i = 0
        while i < count {
            let c = line[i]
            i += 1
            if let delimiter = multiline {
                if c == 92 { i += 1 }
                else if c == delimiter, i + 1 < count, line[i] == c, line[i + 1] == c {
                    multiline = nil
                    i += 2
                }
                continue
            }
            if c == 35 { return }
            guard c == 34 || c == 39 || c == 64 || c == 60 else { continue }
            if c != 64, c != 60, i + 1 < count, line[i] == c, line[i + 1] == c {
                multiline = c
                i += 2
                continue
            }
            let closing: UInt8 = c == 60 ? 62 : c
            while i < count {
                let value = line[i]
                i += 1
                if value == 92 { i += 1 }
                else if value == closing { break }
            }
        }
    }

    private mutating func consume(_ line: String) throws {
        if line.hasPrefix("    endTimeCode = ") { end = Int(line.split(separator: " ").last ?? "") ?? -1; return }
        if line.hasPrefix("    startTimeCode = ") { start = Int(line.split(separator: " ").last ?? "") ?? -1; return }
        if line.hasPrefix("    timeCodesPerSecond = ") { rate = Double(line.split(separator: " ").last ?? "") ?? 0; return }
        if line.hasPrefix("def ") {
            root = line.hasPrefix("def Xform \"MocapScene\"")
            slot = nil
            sourceAudio = false
            return
        }
        guard root else { return }
        if line.hasPrefix("        int mocapSceneVersion = ") {
            version = Int(line.split(separator: " ").last ?? "") ?? 0
            return
        }
        if line.hasPrefix("    def ") || line == "    }" {
            slot = nil
            samples = nil
            sourceAudio = line.hasPrefix("    def SpatialAudio \"SourceAudio\"")
            if sourceAudio { hasAudio = true }
            if line.hasPrefix("    def SkelRoot \"Mesh_"),
               let name = line.split(separator: "\"").dropFirst().first {
                guard bodies.count < 8, bodies[String(name)] == nil else { throw invalid() }
                slot = String(name)
                bodies[String(name)] = Slot()
            }
            return
        }
        if sourceAudio, line.hasPrefix("        uniform asset filePath = @") {
            audioFile = line.hasSuffix("@audio/Source.m4a@") || line.hasSuffix("[audio/Source.m4a]@")
        }
        guard let slot else { return }
        if let samples {
            if line == "        }" { self.samples = nil; return }
            guard line.hasPrefix("            "), let separator = line.firstIndex(of: ":"),
                  let ordinal = Int(line[..<separator].dropFirst(12)),
                  ordinal >= 0, ordinal <= end else { throw invalid() }
            let raw = line[line.index(after: separator)...].trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
            switch samples {
            case .presence:
                guard ordinal == bodies[slot]?.present.count, ["0", "1", "true", "false"].contains(raw) else { throw invalid() }
                bodies[slot]?.present.append(raw == "1" || raw == "true")
            case .confidence:
                let score = Float(raw)
                guard ordinal == bodies[slot]?.confidence.count,
                      raw == "None" || score.map({ (0...1).contains($0) }) == true else { throw invalid() }
                bodies[slot]?.confidence.append(score)
            }
            return
        }
        let prefix = version == 1 ? "comotion" : "mocap"
        if line.hasPrefix("        custom int \(prefix):bodySlot = ") {
            bodies[slot]?.number = Int(line.split(separator: " ").last ?? "") ?? 0
        } else if line == "        bool \(prefix):hasDetection.timeSamples = {" { samples = .presence }
        else if line == "        float \(prefix):confidence.timeSamples = {" { samples = .confidence }
    }

    func slots(parts: [ExportPart]) throws -> [CaptureSlot] {
        let slots = try bodies.map { name, body in
            let id = "/MocapScene/" + name
            let meshes = parts.filter { $0.id.hasPrefix(id + "/") }
            guard (1...8).contains(body.number), name == String(format: "Mesh_%02d", body.number),
                  !meshes.isEmpty, body.present.count == end + 1, body.confidence.count == end + 1,
                  zip(body.present, body.confidence).allSatisfy({ $0 == ($1 != nil) }) else { throw invalid() }
            return CaptureSlot(id: id, number: body.number, parts: meshes, confidence: body.confidence)
        }
        guard slots.reduce(0, { $0 + $1.parts.count }) == parts.count else { throw invalid() }
        return slots.sorted { $0.number < $1.number }
    }

    private func invalid() -> ExportPlayerError {
        .invalid("The MOCAP SCENE has unsupported timing, body slots, or detection samples.")
    }
}
