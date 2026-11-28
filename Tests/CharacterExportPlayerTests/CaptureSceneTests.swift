import Foundation
import Testing
@testable import CharacterExportPlayer

@Test(arguments: [1, 2])
func captureSceneReadsScoresAndValueBlocks(version: Int) throws {
    let prefix = version == 1 ? "comotion" : "mocap"
    let layer = #"""
    #usda 1.0
    (
        startTimeCode = 0
        endTimeCode = 2
        timeCodesPerSecond = 30
    )
    def Xform "MocapScene" (
        customData = {
            int mocapSceneVersion = \#(version)
        }
        documentation = """
        def SkelRoot "Mesh_08"
        """
    )
    {
        def SkelRoot "Mesh_01"
        {
            custom int \#(prefix):bodySlot = 1
            float \#(prefix):confidence.timeSamples = {
                0: 0.8,
                1: None,
                2: 0.2,
            }
            bool \#(prefix):hasDetection.timeSamples = {
                0: 1,
                1: 0,
                2: 1,
            }
        }
    }
    """#
    var reader = CaptureSceneReader()
    try Array(layer.utf8).withUnsafeBufferPointer { try reader.read($0) }
    let slots = try reader.slots(parts: [.init(id: "/MocapScene/Mesh_01/body", name: "body")])
    let scene = CaptureScene(frameRate: reader.rate, frameCount: reader.end + 1, slots: slots, audio: nil)
    let slot = try #require(scene.slots.first)
    #expect(scene.slots.count == 1)
    #expect(scene.confidence(of: slot.id, at: 0) == 0.8)
    #expect(scene.confidence(of: slot.id, at: 1.9 / 30) == nil)
    #expect(scene.confidence(of: slot.id, at: 2.0 / 30) == 0.2)
}

@Test func captureFrameChangesExactlyAtTheRecordedTime() {
    let scene = CaptureScene(frameRate: 23.976, frameCount: 4320, slots: [], audio: nil)
    for frame in 1..<scene.frameCount {
        let boundary = Double(frame) / scene.frameRate
        #expect(scene.frame(at: boundary.nextDown) == frame - 1)
        #expect(scene.frame(at: boundary) == frame)
        #expect(scene.frame(at: boundary.nextUp) == frame)
    }
    #expect(scene.frame(at: -1) == 0)
    #expect(scene.frame(at: scene.duration + 1) == scene.frameCount - 1)
}

@Test func sceneFiltersUsePresentSlotsInBakedRankOrder() {
    let scene = CaptureScene(frameRate: 30, frameCount: 3, slots: [
        CaptureSlot(id: "first", number: 1, parts: [], confidence: [0.9, nil, 0]),
        CaptureSlot(id: "second", number: 2, parts: [], confidence: [0.7, 0.7, nil]),
        CaptureSlot(id: "third", number: 3, parts: [], confidence: [0.2, 0.7, nil]),
    ], audio: nil)

    #expect(scene.visibleSlotIDs(at: 0, confidenceCutoff: 0, bodyLimit: 3) == ["first", "second", "third"])
    #expect(scene.visibleSlotIDs(at: 0, confidenceCutoff: 0.2, bodyLimit: 3) == ["first", "second"])
    #expect(scene.visibleSlotIDs(at: 0, confidenceCutoff: 1, bodyLimit: 3).isEmpty)
    #expect(scene.visibleSlotIDs(at: 1, confidenceCutoff: 0.2, bodyLimit: 1) == ["second"])
    #expect(scene.visibleSlotIDs(at: 2, confidenceCutoff: 0, bodyLimit: 1) == ["first"])
}
