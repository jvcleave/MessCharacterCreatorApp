import AppKit
import MessUSDZImportKit
import RealityKit

/// A single mounted instance of a Creator export. Mount `entity` in a RealityKit scene.
@MainActor
public final class CharacterPlayer {
    public let entity: Entity
    public let name: String
    public let parts: [ExportPart]
    public private(set) var duration: TimeInterval = 0
    public private(set) var time: TimeInterval = 0
    public private(set) var hiddenParts: Set<String> = []
    public private(set) var isWireframe = false
    public let referenceBounds: BoundingBox
    public private(set) var motionBounds: BoundingBox
    public var hasSourceCamera: Bool { sourceCamera != nil }
    public var sourceAspectRatio: Float? { sourceCamera?.aspectRatio }
    private let sourceCamera: USDZCamera?
    private let scopedURL: URL?
    private var surfaces: [PartMaterials] = []
    private var tracks: [Track] = []

    private struct Track {
        let controller: AnimationPlaybackController
        let rootOffsets: [SIMD3<Float>]
        let interval: Double
    }

    public static func open(_ url: URL) async throws -> CharacterPlayer {
        let access = url.startAccessingSecurityScopedResource()
        // Keep access through lazy framework reads on the mounted instance.
        let scope = access ? url : nil
        let asset: ExportAsset
        let entity: Entity
        do {
            asset = try await ExportAsset.read(url)
            try Task.checkCancellation()
            entity = try await Entity(contentsOf: url)
            try Task.checkCancellation()
        } catch {
            scope?.stopAccessingSecurityScopedResource()
            throw error
        }
        let player = CharacterPlayer(asset: asset, entity: entity, scopedURL: scope)
        try await player.prepare()
        return player
    }

    private init(asset: ExportAsset, entity: Entity, scopedURL: URL?) {
        self.entity = entity
        self.name = asset.name
        self.parts = asset.parts
        self.sourceCamera = asset.camera
        self.scopedURL = scopedURL
        let bounds = entity.visualBounds(relativeTo: entity)
        referenceBounds = bounds
        motionBounds = bounds
    }

    private func prepare() async throws {
        guard all(abs(referenceBounds.center) .< SIMD3(repeating: Float.infinity)),
              all(abs(referenceBounds.extents) .< SIMD3(repeating: Float.infinity)), referenceBounds.extents != .zero else {
            throw ExportPlayerError.invalid("The export has no finite visible bounds.")
        }
        var pending = [(entity, "")]
        var matched: Set<String> = []
        while let (node, path) = pending.popLast() {
            try Task.checkCancellation()
            for child in node.children {
                pending.append((child, path + "/" + child.name))
            }
            guard let model = node as? ModelEntity, let component = model.model else { continue }
            let binding = try PartMaterials(entity: model, component: component, rootPath: path, parts: parts)
            matched.formUnion(binding.ids)
            surfaces.append(binding)
            guard let animation = model.availableAnimations.compactMap({ $0.definition as? SampledAnimation<JointTransforms> }).first else { continue }
            let length = animation.duration
            guard length.isFinite, length > 0, animation.frameInterval > 0 else {
                throw ExportPlayerError.invalid("The joint animation has invalid timing.")
            }
            let held = try AnimationResource.generate(with: AnimationView(source: animation, fillMode: .forwards, trimEnd: length + 1))
            let controller = model.playAnimation(held, transitionDuration: 0, startsPaused: true)
            controller.speed = 0
            controller.time = 0
            let world = model.transformMatrix(relativeTo: entity)
            let rootName = animation.jointNames.first
            let index = rootName.flatMap { model.jointNames.firstIndex(of: $0) }
            let reference = index.flatMap { model.jointTransforms.indices.contains($0) ? model.jointTransforms[$0].translation : nil }
            let roots = animation.frames.map { $0.first?.translation }
            let (offsets, minimum, maximum) = try await Self.measureTravel(roots, reference: reference, world: world)
            motionBounds.formUnion(BoundingBox(min: referenceBounds.min + minimum, max: referenceBounds.max + maximum))
            tracks.append(Track(controller: controller, rootOffsets: offsets, interval: Double(animation.frameInterval)))
            duration = max(duration, length)
        }
        guard matched == Set(parts.map(\.id)) else {
            throw ExportPlayerError.invalid("Some USD mesh parts could not be matched to drawable geometry.")
        }
    }

    @concurrent private nonisolated static func measureTravel(
        _ roots: [SIMD3<Float>?], reference: SIMD3<Float>?, world: simd_float4x4
    ) async throws -> ([SIMD3<Float>], SIMD3<Float>, SIMD3<Float>) {
        guard let reference else { return ([], .zero, .zero) }
        var offsets: [SIMD3<Float>] = []
        offsets.reserveCapacity(roots.count)
        var minimum = SIMD3<Float>.zero
        var maximum = SIMD3<Float>.zero
        for root in roots {
            try Task.checkCancellation()
            guard let root else { return ([], .zero, .zero) }
            let value = world * SIMD4(root - reference, 0)
            let offset = SIMD3(value.x, value.y, value.z)
            guard all(abs(offset) .< SIMD3(repeating: Float.infinity)) else {
                throw ExportPlayerError.invalid("The animation contains an invalid root position.")
            }
            minimum = simd_min(minimum, offset)
            maximum = simd_max(maximum, offset)
            offsets.append(offset)
        }
        return (offsets, minimum, maximum)
    }

    public func seek(to seconds: TimeInterval) {
        guard seconds.isFinite else { return }
        time = min(max(seconds, 0), duration)
        for track in tracks { track.controller.time = time }
    }

    public func setVisible(_ visible: Bool, partID: String) {
        guard parts.contains(where: { $0.id == partID }) else { return }
        if visible { hiddenParts.remove(partID) } else { hiddenParts.insert(partID) }
        for surface in surfaces where surface.ids.contains(partID) {
            surface.apply(hidden: hiddenParts, wireframe: isWireframe)
        }
    }

    public func setWireframe(_ enabled: Bool) {
        guard isWireframe != enabled else { return }
        isWireframe = enabled
        for surface in surfaces { surface.apply(hidden: hiddenParts, wireframe: enabled) }
    }

    public var followCenter: SIMD3<Float>? {
        guard tracks.count == 1, let track = tracks.first, !track.rootOffsets.isEmpty else { return nil }
        let position = min(time / track.interval, Double(track.rootOffsets.count - 1))
        let lower = Int(position)
        let first = track.rootOffsets[lower]
        let next = track.rootOffsets[min(lower + 1, track.rootOffsets.count - 1)]
        return referenceBounds.center + first + (next - first) * Float(position - Double(lower))
    }

    /// Keep the viewport at sourceAspectRatio to preserve the recorded projection.
    public func applySourceCamera(to camera: Entity) {
        guard let sourceCamera else { return }
        if case .perspective(let fov) = sourceCamera.projection {
            var lens = PerspectiveCameraComponent()
            lens.fieldOfViewOrientation = .vertical
            lens.fieldOfViewInDegrees = fov
            lens.near = sourceCamera.nearClipMeters
            lens.far = sourceCamera.farClipMeters
            camera.components.remove(OrthographicCameraComponent.self)
            camera.components.set(lens)
            camera.setTransformMatrix(sourceCamera.worldTransform, relativeTo: entity.parent)
        }
    }

    isolated deinit {
        for track in tracks { track.controller.stop() }
        entity.removeFromParent()
        scopedURL?.stopAccessingSecurityScopedResource()
    }
}
