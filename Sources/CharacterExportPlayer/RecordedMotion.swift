import CMData
import Foundation
import simd

/// One validated recording can drive multiple mapped Humans on the same clock.
public final class RecordedMotion: Sendable {
    public let frameRate: Double
    public let resolution: SIMD2<Int>
    public var frameCount: Int { selections.count }
    public var duration: Double { Double(frameCount - 1) / frameRate }
    private struct Selection: Sendable {
        let frame: Int
        let person: Int
    }
    private let reader: RigMotionArchiveReader
    private let selections: [Selection?]
    let origin: SIMD3<Float>
    let pelvisMinimum: SIMD3<Float>
    let pelvisMaximum: SIMD3<Float>

    @concurrent public static func open(_ url: URL) async throws -> RecordedMotion {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let info = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard info.isRegularFile == true, let size = info.fileSize, size >= 128,
              size <= CoMotionArchiveFormat.maximumArchiveByteCount else {
            throw ExportPlayerError.invalid("Choose a CoMotion frames.bin recording.")
        }
        let reader = try RigMotionArchiveReader(Data(contentsOf: url, options: .mappedIfSafe))
        var selections: [Selection?] = []
        selections.reserveCapacity(reader.count)
        var previous: Selection?
        var origin: SIMD3<Float>?
        var minimum = SIMD3<Float>(repeating: .infinity)
        var maximum = SIMD3<Float>(repeating: -.infinity)
        for ordinal in 0..<reader.count {
            try Task.checkCancellation()
            if case .available(let people) = try reader.frame(at: ordinal).status {
                var winner: Int?
                var confidence: Float = 0.20
                for (index, person) in people.enumerated() where person.confidence > confidence {
                    confidence = person.confidence
                    winner = index
                }
                if let winner {
                    let best = people[winner]
                    previous = Selection(frame: ordinal, person: winner)
                    let position = Self.sceneSpace(best.translation)
                    let first = origin ?? position
                    origin = first
                    let pelvis = Self.registeredPelvis(best) - first
                    guard all(abs(pelvis) .< SIMD3(repeating: Float.infinity)) else {
                        throw ExportPlayerError.invalid("The recording contains a nonfinite pelvis placement.")
                    }
                    minimum = simd_min(minimum, pelvis)
                    maximum = simd_max(maximum, pelvis)
                }
            }
            selections.append(previous)
        }
        guard let origin else { throw ExportPlayerError.invalid("The recording has no body above the 0.20 confidence cutoff.") }
        return RecordedMotion(reader: reader, selections: selections, origin: origin, minimum: minimum, maximum: maximum)
    }

    private init(reader: RigMotionArchiveReader, selections: [Selection?],
                 origin: SIMD3<Float>, minimum: SIMD3<Float>, maximum: SIMD3<Float>) {
        self.reader = reader
        self.selections = selections
        frameRate = Double(reader.metadata.encodedFrameRate)
        resolution = SIMD2(reader.metadata.encodedWidth, reader.metadata.encodedHeight)
        self.origin = origin
        pelvisMinimum = minimum
        pelvisMaximum = maximum
    }

    func person(at frame: Int) throws -> RigMotionPerson? {
        guard let selection = selections[frame] else { return nil }
        guard case .available(let people) = try reader.frame(at: selection.frame).status,
              people.indices.contains(selection.person) else {
            throw ExportPlayerError.invalid("The recording changed after its index was read.")
        }
        return people[selection.person]
    }

    public func frame(at seconds: Double) -> Int {
        guard seconds.isFinite else { return 0 }
        return min(Int((min(max(seconds, 0), duration) * frameRate + 1e-8).rounded(.down)), frameCount - 1)
    }

    static func registeredPelvis(_ person: RigMotionPerson) -> SIMD3<Float> {
        let v = person.values
        // Multiply the source pelvis reference (0, -0.20, 0) by the root's row-major rotation.
        let rotated = -0.20 * SIMD3(v[1], v[4], v[7])
        return sceneSpace(rotated + SIMD3(v[216], v[217], v[218]) + person.translation)
    }

    static func sceneSpace(_ cameraPoint: SIMD3<Float>) -> SIMD3<Float> {
        cameraPoint * SIMD3(1, -1, -1)
    }
}
