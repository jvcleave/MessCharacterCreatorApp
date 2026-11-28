import AppKit
import RealityKit

@MainActor
struct RegionColorsDisplay {
    let entity = Entity()
    private let emphasis = ModelEntity()

    init(geometry: RegionColorsGeometry) throws {
        var body = MeshDescriptor()
        body.positions = MeshBuffer(geometry.positions)
        body.primitives = .triangles(geometry.indices)
        body.materials = .perFace(geometry.materialIndices)
        let fill = ModelEntity(mesh: try MeshResource.generate(from: [body]), materials: geometry.regions.map {
            let color = $0.color
            return Self.material(NSColor(srgbRed: CGFloat((color >> 16) & 255) / 255,
                                         green: CGFloat((color >> 8) & 255) / 255,
                                         blue: CGFloat(color & 255) / 255, alpha: 1))
        })
        entity.addChild(fill)
        if let lines = try Self.outlines(geometry.boundaries, radius: 0.00115) {
            entity.addChild(ModelEntity(mesh: lines, materials: [Self.material(NSColor(srgbRed: 0.07, green: 0.08, blue: 0.11, alpha: 1))]))
        }
        entity.addChild(emphasis)
    }

    func focus(_ index: UInt32?, in geometry: RegionColorsGeometry) throws {
        guard let index else { emphasis.model = nil; return }
        let edges = geometry.boundaries.filter { $0.owners.contains(index) }
        if let mesh = try Self.outlines(edges, radius: 0.0023) {
            emphasis.model = ModelComponent(mesh: mesh, materials: [Self.material(.white)])
        } else {
            emphasis.model = nil
        }
    }

    private static func material(_ color: NSColor) -> UnlitMaterial {
        var material = UnlitMaterial(applyPostProcessToneMap: false)
        material.color = .init(tint: color)
        material.faceCulling = .none
        return material
    }

    /// Small depth-tested prisms follow surface edges as the camera orbits.
    private static func outlines(_ edges: [RegionColorsGeometry.Boundary], radius: Float) throws -> MeshResource? {
        guard !edges.isEmpty else { return nil }
        var positions: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        positions.reserveCapacity(edges.count * 8)
        indices.reserveCapacity(edges.count * 24)
        for edge in edges {
            let delta = edge.end - edge.start
            guard simd_length_squared(delta) > 0 else { continue }
            let axis = simd_normalize(delta)
            let reference: SIMD3<Float> = abs(axis.y) < 0.9 ? [0, 1, 0] : [1, 0, 0]
            let right = radius * simd_normalize(simd_cross(axis, reference))
            let up = simd_cross(axis, right)
            let start = UInt32(positions.count)
            for point in [edge.start - axis * radius, edge.end + axis * radius] {
                positions.append(contentsOf: [point + right, point + up, point - right, point - up])
            }
            for side: UInt32 in 0..<4 {
                let first = start + side
                let next = start + (side + 1) % 4
                indices.append(contentsOf: [first, next, first + 4, next, next + 4, first + 4])
            }
        }
        guard !indices.isEmpty else { return nil }
        var mesh = MeshDescriptor()
        mesh.positions = MeshBuffer(positions)
        mesh.primitives = .triangles(indices)
        return try MeshResource.generate(from: [mesh])
    }
}
