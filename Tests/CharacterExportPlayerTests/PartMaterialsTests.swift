import RealityKit
import Testing
@testable import CharacterExportPlayer

@MainActor
@Test func meshesSharingAMaterialHaveIndependentVisibility() throws {
    var contents = MeshResource.Contents()
    for name in ["left", "right"] {
        var part = MeshResource.Part(id: name, materialIndex: 0)
        part.positions = MeshBuffers.Positions([.zero, [1, 0, 0], [0, 1, 0]])
        part.triangleIndices = MeshBuffers.TriangleIndices([0, 1, 2])
        contents.models.insert(.init(id: name, parts: [part]))
        contents.instances.insert(.init(id: name, model: name))
    }
    let shared = PhysicallyBasedMaterial()
    let mesh = try MeshResource.generate(from: contents)
    let entity = ModelEntity(mesh: mesh, materials: [shared])
    let binding = try PartMaterials(
        entity: entity, component: #require(entity.model), rootPath: "/Human",
        parts: [.init(id: "/Human/left", name: "Sleeve"), .init(id: "/Human/right", name: "Sleeve")]
    )
    binding.apply(hidden: ["/Human/left"], wireframe: true)
    let model = try #require(entity.model)
    let left = try #require(model.mesh.contents.models.first { $0.id == "left" }?.parts.first?.materialIndex)
    let right = try #require(model.mesh.contents.models.first { $0.id == "right" }?.parts.first?.materialIndex)
    #expect(left != right)
    #expect(model.materials[left] is UnlitMaterial)
    #expect((model.materials[right] as? PhysicallyBasedMaterial)?.triangleFillMode == .lines)
    binding.apply(hidden: [], wireframe: false)
    let restored = try #require(entity.model)
    #expect((restored.materials[left] as? PhysicallyBasedMaterial)?.triangleFillMode == .fill)
    #expect((restored.materials[right] as? PhysicallyBasedMaterial)?.triangleFillMode == .fill)
}
