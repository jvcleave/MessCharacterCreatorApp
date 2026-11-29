import Foundation
import MessUSDZImportKit
import ZIPFoundation

/// Slot numbers identify the producer's confidence-ranked or tracked bodies.
public struct CaptureSlot: Identifiable, Sendable {
    public let id: String
    public let number: Int
    public let parts: [ExportPart]
    let confidence: [(frame: Int, score: Float?)]

    func confidence(at frame: Int) -> Float? {
        guard let first = confidence.first else { return nil }
        if frame <= first.frame { return first.score }
        var lower = 0
        var upper = confidence.count
        while upper - lower > 1 {
            let middle = (lower + upper) / 2
            if confidence[middle].frame <= frame { lower = middle }
            else { upper = middle }
        }
        let sample = confidence[lower]
        guard let score = sample.score else { return nil }
        // A value block starts at its own frame. Hold the preceding score up to it.
        guard upper < confidence.count, let next = confidence[upper].score else { return score }
        let fraction = Float(frame - sample.frame) / Float(confidence[upper].frame - sample.frame)
        return score + fraction * (next - score)
    }
}

public struct CaptureScene: Sendable {
    /// Maximum number of bodies that can be displayed at once.
    public static let maximumBodySlots = 48

    public let frameRate: Double
    public let frameCount: Int
    public let slots: [CaptureSlot]
    public var maximumVisibleBodies: Int { min(slots.count, Self.maximumBodySlots) }
    public var duration: Double { Double(frameCount - 1) / frameRate }
    let audio: Data?

    public func frame(at seconds: Double) -> Int {
        guard seconds.isFinite, seconds > 0 else { return 0 }
        if seconds >= duration { return frameCount - 1 }
        // Compare in seconds so rounding the product cannot advance a frame early.
        let nearest = Int((seconds * frameRate).rounded())
        return Double(nearest) / frameRate > seconds ? nearest - 1 : nearest
    }

    /// The confidence is absent exactly when the slot has no detection.
    public func confidence(of slotID: String, at seconds: Double) -> Float? {
        slots.first { $0.id == slotID }?.confidence(at: frame(at: seconds))
    }

    func visibleSlotIDs(at frame: Int, confidenceCutoff: Float, bodyLimit: Int) -> Set<String> {
        // Preserve authored slot order. Detector-only scenes order it by confidence.
        Set(slots.lazy.filter { slot in
            guard let confidence = slot.confidence(at: frame) else { return false }
            return confidenceCutoff == 0 || confidence > confidenceCutoff
        }.prefix(bodyLimit).map(\.id))
    }

    // The pinned OpenUSD bridge composes both ASCII and binary layers in process.
    // Read its canonical layer text because USDZImportResult does not expose custom scores.
    static func read(_ url: URL, parts: [ExportPart]) async throws -> CaptureScene {
        var reader = CaptureSceneReader()
        do {
            // The public layer read retains sampled joint arrays and needs its own budget.
            let maximumMetadataLayerBytes = 768 * 1024 * 1024
            let text = try await USDLayerReader.flattenedText(sourceURL: url, maximumBytes: maximumMetadataLayerBytes)
            try text.withUnsafeBytes { try reader.read($0.bindMemory(to: UInt8.self)) }
        } catch let error as USDZImportError {
            throw ExportPlayerError.invalid(error.localizedDescription)
        }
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
        var trackID: UInt64?
        var presence: [(frame: Int, present: Bool)] = []
        var confidence: [(frame: Int, score: Float?)] = []

        func hasConsistentSamples(frameCount: Int) -> Bool {
            guard let firstPresence = presence.first, let firstScore = confidence.first,
                  firstPresence.present == (firstScore.score != nil) else { return false }
            if trackID == nil, presence.count != frameCount || confidence.count != frameCount { return false }

            // Presence holds between keys. A confidence value block holds the same way.
            let presenceChanges = zip(presence, presence.dropFirst()).lazy
                .filter { $0.present != $1.present }.map { $1.frame }
            let confidenceChanges = zip(confidence, confidence.dropFirst()).lazy
                .filter { ($0.score != nil) != ($1.score != nil) }.map { $1.frame }
            return presenceChanges.elementsEqual(confidenceChanges)
        }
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
                guard bodies[String(name)] == nil else { throw invalid() }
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
                guard ordinal > (bodies[slot]?.presence.last?.frame ?? -1),
                      ["0", "1", "true", "false"].contains(raw) else { throw invalid() }
                bodies[slot]?.presence.append((ordinal, raw == "1" || raw == "true"))
            case .confidence:
                let score = Float(raw)
                guard ordinal > (bodies[slot]?.confidence.last?.frame ?? -1),
                      raw == "None" || score.map({ (0...1).contains($0) }) == true else { throw invalid() }
                bodies[slot]?.confidence.append((ordinal, score))
            }
            return
        }
        let prefix = version == 1 ? "comotion" : "mocap"
        if line.hasPrefix("        custom int \(prefix):bodySlot = ") {
            bodies[slot]?.number = Int(line.split(separator: " ").last ?? "") ?? 0
        } else if version == 2, line.hasPrefix("        custom uint64 mocap:trackID = ") {
            bodies[slot]?.trackID = UInt64(line.split(separator: " ").last ?? "")
        } else if line == "        bool \(prefix):hasDetection.timeSamples = {" { samples = .presence }
        else if line == "        float \(prefix):confidence.timeSamples = {" { samples = .confidence }
    }

    func slots(parts: [ExportPart]) throws -> [CaptureSlot] {
        let displayLimit = CaptureScene.maximumBodySlots
        if bodies.count > displayLimit || bodies.values.contains(where: { $0.number > displayLimit }) {
            // Tracked scenes can have more identities across the take than bodies in view.
            guard Set(bodies.values.compactMap(\.trackID)).count == bodies.count else { throw invalid() }
        }
        let root = "/MocapScene/"
        var partsBySlot: [String: [ExportPart]] = [:]
        for part in parts {
            let path = part.id.dropFirst(root.count)
            guard part.id.hasPrefix(root), let separator = path.firstIndex(of: "/") else { throw invalid() }
            let slot = String(path[..<separator])
            guard bodies[slot] != nil, separator < path.index(before: path.endIndex) else { throw invalid() }
            partsBySlot[slot, default: []].append(part)
        }
        let slots = try bodies.map { name, body in
            guard body.number > 0, name == String(format: "Mesh_%02ld", body.number), let meshes = partsBySlot[name],
                  body.hasConsistentSamples(frameCount: end + 1) else { throw invalid() }
            return CaptureSlot(id: root + name, number: body.number, parts: meshes, confidence: body.confidence)
        }
        return slots.sorted { $0.number < $1.number }
    }

    private func invalid() -> ExportPlayerError {
        .invalid("The MOCAP SCENE has unsupported timing, body slots, or detection samples.")
    }
}
