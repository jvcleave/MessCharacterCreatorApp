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

@MainActor
@Test func flattenedGeometryScopePreservesMeshIdentityWithinItsBranch() throws {
    let meshID = "Mesh22"
    var part = MeshResource.Part(id: meshID, materialIndex: 0)
    part.positions = MeshBuffers.Positions([.zero, [1, 0, 0], [0, 1, 0]])
    part.triangleIndices = MeshBuffers.TriangleIndices([0, 1, 2])
    var contents = MeshResource.Contents()
    contents.models.insert(.init(id: meshID, parts: [part]))
    contents.instances.insert(.init(id: meshID, model: meshID))
    let mesh = try MeshResource.generate(from: contents)
    let material = PhysicallyBasedMaterial()
    let first = ModelEntity(mesh: mesh, materials: [material])
    let second = ModelEntity(mesh: mesh, materials: [material])
    let firstPath = "/World/Model1/Geom/Mesh22"
    let secondPath = "/World/Model10/Geom/Mesh22"
    let parts = [ExportPart(id: firstPath, name: meshID), ExportPart(id: secondPath, name: meshID)]

    let firstBinding = try PartMaterials(
        entity: first, component: #require(first.model), rootPath: "/World/Model1/Mesh22", parts: parts
    )
    let secondBinding = try PartMaterials(
        entity: second, component: #require(second.model), rootPath: "/World/Model10/Mesh22", parts: parts
    )
    firstBinding.apply(hidden: [firstPath], wireframe: false)
    secondBinding.apply(hidden: [firstPath], wireframe: false)

    #expect(firstBinding.ids == [firstPath])
    #expect(secondBinding.ids == [secondPath])
    #expect(first.model?.materials.first is UnlitMaterial)
    #expect(second.model?.materials.first is PhysicallyBasedMaterial)
}
