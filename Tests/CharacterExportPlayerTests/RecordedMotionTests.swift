import CMData
import Foundation
import Testing
@testable import CharacterExportPlayer

@Test func recordingKeepsEmptyFramesAndHoldsTheStrongestDetection() async throws {
    func person(_ x: Float, confidence: Float) throws -> RigMotionPerson {
        let rotation: [Float] = [1, 0, 0, 0, 1, 0, 0, 0, 1]
        let values: [Float] = Array(Array(repeating: rotation, count: 24).joined()) + [0, 0, 0, x, 2, 3]
        return try RigMotionPerson(confidence: confidence, values: values)
    }
    let first = try person(4, confidence: 0.8)
    let next = try person(7, confidence: 0.9)
    let frames: [RigMotionFrame.Status] = [
        .available([try person(2, confidence: 0.20)]),
        .available([first, try person(6, confidence: 0.8)]),
        .failed(.prediction), .available([]), .available([first, next]),
    ]
    let metadata = CoMotionArchiveMetadata(videoSourceID: UUID(), encodedArtifactGeneration: UUID(),
        encodedWidth: 576, encodedHeight: 1024, encodedFrameRate: 30, resizingMode: "fit",
        frameRateConversionMode: "native", modelCompatibilityVersion: 2, smplCompatibilityVersion: 1)
    let archive = try RigMotionArchive(metadata: metadata, frames: frames.enumerated().map {
        RigMotionFrame(videoFrameOrdinal: $0.offset, sourceFrameIndex: $0.offset, status: $0.element)
    })
    let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    try RigMotionArchiveCodec.encode(archive).write(to: url)
    let motion = try await RecordedMotion.open(url)
    #expect(motion.frameCount == 5)
    #expect(motion.frame(at: 100) == 4)
    #expect(motion.origin == SIMD3(4, -2, -3))
    #expect(try motion.person(at: 0) == nil)
    for frame in 1...3 { #expect(try motion.person(at: frame) == first) }
    #expect(try motion.person(at: 4) == next)
}
