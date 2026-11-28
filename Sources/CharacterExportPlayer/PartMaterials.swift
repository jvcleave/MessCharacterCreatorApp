import AppKit
import RealityKit

/// USD meshes may share a RealityKit ModelEntity. Resolve each drawable to its USD
/// mesh once and, when needed, give shared material slots independent indices.
@MainActor
struct PartMaterials {
    let entity: ModelEntity
    let ids: Set<String>
    private let owners: [Int: String]
    private let shaded: [any Material]
    private let lines: [any Material]
    private static let invisible: UnlitMaterial = {
        var material = UnlitMaterial(color: .clear)
        material.blending = .transparent(opacity: .init(floatLiteral: 0))
        material.writesDepth = false
        return material
    }()

    init(entity: ModelEntity, component original: ModelComponent, rootPath: String, parts: [ExportPart]) throws {
        var component = original
        var contents = component.mesh.contents
        var materials = component.materials
        var owners: [Int: String] = [:]
        var remapped = false
        let candidates = parts.filter { $0.id == rootPath || $0.id.hasPrefix(rootPath + "/") }
        for var model in contents.models {
            let meshSuffix = "/" + model.id
            var matches = candidates.filter { $0.id.hasSuffix(meshSuffix) }
            if matches.isEmpty, contents.models.count == 1, rootPath.hasSuffix(meshSuffix) {
                // RealityKit can omit a USD scope between a standalone mesh and its parent.
                let parentPrefix = rootPath.dropLast(model.id.count)
                matches = parts.filter { $0.id.hasPrefix(parentPrefix) && $0.id.hasSuffix(meshSuffix) }
            }
            guard matches.count == 1, let owner = matches.first?.id else {
                throw ExportPlayerError.invalid("Could not identify the exported mesh for " + model.id + ".")
            }
            for var part in model.parts {
                let index = part.materialIndex
                guard original.materials.indices.contains(index) else {
                    throw ExportPlayerError.invalid("The mesh has an invalid material binding.")
                }
                if let previous = owners[index], previous != owner {
                    part.materialIndex = materials.count
                    materials.append(original.materials[index])
                    model.parts.update(part)
                    remapped = true
                }
                owners[part.materialIndex] = owner
            }
            if remapped { contents.models.update(model) }
        }
        if remapped {
            component.mesh = try MeshResource.generate(from: contents)
            component.materials = materials
            entity.model = component
        }
        self.entity = entity
        self.owners = owners
        self.ids = Set(owners.values)
        self.shaded = materials
        self.lines = materials.map { original -> any Material in
            if var pbr = original as? PhysicallyBasedMaterial {
                pbr.triangleFillMode = .lines
                pbr.faceCulling = .none
                return pbr
            }
            var wire = UnlitMaterial(color: .lightGray)
            wire.triangleFillMode = .lines
            wire.faceCulling = .none
            return wire
        }
    }

    func apply(hidden: Set<String>, wireframe: Bool) {
        var materials = wireframe ? lines : shaded
        for (index, id) in owners where hidden.contains(id) { materials[index] = Self.invisible }
        entity.model?.materials = materials
    }
}
