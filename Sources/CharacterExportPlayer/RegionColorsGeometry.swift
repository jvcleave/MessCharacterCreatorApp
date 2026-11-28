import MessUSDZImportKit
import simd

public struct ExportMaterialRegion: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    /// The region fill in sRGB, with red in the highest byte.
    public let color: UInt32
}

struct RegionColorsGeometry: Sendable {
    static let bodyPath = "/Human/body"

    let regions: [ExportMaterialRegion]
    let worldTransform: simd_float4x4
    let positions: [SIMD3<Float>]
    let indices: [UInt32]
    let materialIndices: [UInt32]
    let boundaries: [Boundary]

    struct Boundary: Sendable {
        let start: SIMD3<Float>
        let end: SIMD3<Float>
        let owners: Set<UInt32>
    }

    static func read(_ result: USDZImportResult) throws -> Self? {
        guard result.skeletons["/Human/Rig"]?.animationPath == nil,
              let node = result.nodes.first(where: { $0.sourcePath == bodyPath && $0.isEnabled }),
              node.parts.count == 1, let body = node.parts.first, !body.regions.isEmpty else { return nil }
        let world: simd_float4x4
        if let skin = body.skin {
            guard let skeleton = result.skeletons[skin.skeletonPath] else { return nil }
            world = skeleton.worldTransform
        } else {
            var transform = node.localTransform
            var parentID = node.parentID
            while let id = parentID, let parent = result.nodes.first(where: { $0.id == id }) {
                transform = parent.localTransform * transform
                parentID = parent.parentID
            }
            world = transform
        }
        return try Self(positions: body.geometry.positions, indices: body.geometry.triangleIndices,
                        subsets: body.regions, worldTransform: world)
    }

    private init?(positions: [SIMD3<Float>], indices: [UInt32], subsets: [USDZMeshRegion],
                  worldTransform: simd_float4x4) throws {
        var regions: [ExportMaterialRegion] = []
        var materials = [UInt32](repeating: .max, count: indices.count / 3)
        for subset in subsets {
            guard let color = Self.colors[subset.id] else { return nil }
            let material = UInt32(regions.count)
            regions.append(.init(id: subset.id, name: subset.displayName, color: color))
            for ordinal in subset.triangleOrdinals {
                guard materials.indices.contains(ordinal), materials[ordinal] == .max else { return nil }
                materials[ordinal] = material
            }
        }
        guard !materials.contains(.max) else { return nil }
        self.regions = regions
        self.worldTransform = worldTransform
        self.positions = positions
        self.indices = indices
        self.materialIndices = materials
        self.boundaries = try Self.boundaries(positions: positions, indices: indices, owners: materials)
    }

    private struct Edge: Hashable {
        let first: UInt32
        let second: UInt32

        init(_ start: UInt32, _ end: UInt32) {
            first = min(start, end)
            second = max(start, end)
        }
    }

    private struct EdgeUse {
        var count = 0
        var owners: Set<UInt32> = []

        mutating func add(_ owner: UInt32) {
            count += 1
            owners.insert(owner)
        }
    }

    static func boundaries(positions: [SIMD3<Float>], indices: [UInt32], owners: [UInt32]) throws -> [Boundary] {
        // Matching positions weld UV seams without changing the rendered vertex data.
        var representative: [SIMD3<Float>: UInt32] = [:]
        let welded = positions.enumerated().map { index, position in
            if let existing = representative[position] { return existing }
            let first = UInt32(index)
            representative[position] = first
            return first
        }
        var edges: [Edge: EdgeUse] = [:]
        for (triangle, owner) in owners.enumerated() {
            if triangle.isMultiple(of: 1024) { try Task.checkCancellation() }
            let start = triangle * 3
            let a = welded[Int(indices[start])]
            let b = welded[Int(indices[start + 1])]
            let c = welded[Int(indices[start + 2])]
            guard a != b, b != c, c != a else { continue }
            edges[Edge(a, b), default: .init()].add(owner)
            edges[Edge(b, c), default: .init()].add(owner)
            edges[Edge(c, a), default: .init()].add(owner)
        }
        return edges.compactMap { edge, use in
            guard use.count == 1 || use.owners.count > 1 else { return nil }
            return Boundary(start: positions[Int(edge.first)], end: positions[Int(edge.second)], owners: use.owners)
        }
    }

    private static let colors: [String: UInt32] = [
        "skin.face": 0xFFAE42, "skin.scalp": 0x496DDB, "skin.neck": 0x5DD5A0,
        "skin.torso": 0x8A81F8, "skin.pelvis": 0xF873A5,
        "skin.ear.left": 0x12A08A, "skin.ear.right": 0xD44487,
        "eye.left": 0x9EEDFA, "eye.right": 0x9FC8FF, "mouth.interior": 0xC9525A,
        "skin.upper_arm.left": 0xED6F59, "skin.forearm.left": 0xFFE081, "skin.hand.left": 0xA456C9,
        "skin.upper_arm.right": 0x5EC8F2, "skin.forearm.right": 0xC3E86E, "skin.hand.right": 0xD88032,
        "skin.thigh.left": 0x31ABCE, "skin.lower_leg.left": 0xF5B7E4, "skin.foot.left": 0x2E8D67,
        "skin.thigh.right": 0xE989BB, "skin.lower_leg.right": 0x8CD6BA, "skin.foot.right": 0x6266B2,
    ]
}
