import Testing
@testable import CharacterExportPlayer

@Test func regionOutlinesCrossUVSeamsWithoutDuplicatingSharedEdges() throws {
    let positions: [SIMD3<Float>] = [
        [0, 0, 0], [1, 0, 0], [0, 1, 0],
        [1, 0, 0], [0, 1, 0], [1, 1, 0],
    ]
    let indices: [UInt32] = [0, 1, 2, 4, 3, 5]

    let oneRegion = try RegionColorsGeometry.boundaries(positions: positions, indices: indices, owners: [0, 0])
    #expect(oneRegion.count == 4)
    #expect(oneRegion.allSatisfy { $0.owners == [0] })

    let twoRegions = try RegionColorsGeometry.boundaries(positions: positions, indices: indices, owners: [0, 1])
    #expect(twoRegions.count == 5)
    let sharedEdges = twoRegions.filter { $0.owners == [0, 1] }
    #expect(sharedEdges.count == 1)
    let shared = try #require(sharedEdges.first)
    #expect(Set([shared.start, shared.end]) == Set([positions[1], positions[2]]))
}
