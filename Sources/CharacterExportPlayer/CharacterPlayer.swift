import AppKit
import AVFAudio
import MessUSDZImportKit
import RealityKit

/// A single mounted instance of a Creator export. Mount `entity` in a RealityKit scene.
@MainActor
public final class CharacterPlayer {
    public let entity: Entity
    public let name: String
    public let parts: [ExportPart]
    public let captureScene: CaptureScene?
    public var hasSourceAudio: Bool { audio != nil }
    private var audio: AVAudioPlayer?
    private var slotEntities: [String: Entity] = [:]
    private var sceneFrame: Int?
    private var animationTime: TimeInterval {
        if let captureScene, let sceneFrame { return Double(sceneFrame) / captureScene.frameRate }
        return time
    }
    private var sceneConfidenceCutoff: Float = 0
    private var sceneBodyLimit: Int
    public private(set) var duration: TimeInterval = 0
    public private(set) var time: TimeInterval = 0
    public private(set) var hiddenParts: Set<String> = []
    public private(set) var isWireframe = false
    public private(set) var isShowingRegionColors = false
    /// Verified regions available for a single Human in its reference pose.
    public var materialRegions: [ExportMaterialRegion] {
        duration == 0 ? regionGeometry?.regions ?? [] : []
    }
    public let referenceBounds: BoundingBox
    public private(set) var motionBounds: BoundingBox
    public var hasSourceCamera: Bool { recording != nil || sourceCamera != nil }
    public var sourceAspectRatio: Float? {
        if let recording { return Float(recording.resolution.x) / Float(recording.resolution.y) }
        return sourceCamera?.aspectRatio
    }
    public var supportsRecording: Bool { mappedSkeleton != nil && recordingModel != nil }
    public private(set) var recording: RecordedMotion?
    public private(set) var displayedRecordingFrame: Int?
    private let mappedSkeleton: USDZSkeleton?
    private weak var recordingModel: ModelEntity?
    private var rig: RecordedRig?
    private var rootOffset = SIMD3<Float>.zero
    private var nextFrame: Int?
    private var sampling: Task<Void, Never>?
    public var didPresentRecordingFrame: (@MainActor () -> Void)?
    private var recordingGeneration = UUID()
    private var replacementRequest = UUID()
    private var exactSeekRequest: UUID?
    private let sourceCamera: USDZCamera?
    private let scopedURL: URL?
    private var surfaces: [PartMaterials] = []
    private let regionGeometry: RegionColorsGeometry?
    private let originalRootTransform: simd_float4x4
    private var regionDisplay: RegionColorsDisplay?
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
        self.captureScene = asset.captureScene
        self.sceneBodyLimit = asset.captureScene?.maximumVisibleBodies ?? 1
        self.sourceCamera = asset.camera
        self.mappedSkeleton = asset.mappedSkeleton
        self.scopedURL = scopedURL
        self.regionGeometry = asset.regionColors
        self.originalRootTransform = entity.transform.matrix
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
            // The host owns the viewport camera. Preserve the exported lens and transform in sourceCamera.
            node.components.remove(PerspectiveCameraComponent.self)
            node.components.remove(OrthographicCameraComponent.self)
            if captureScene?.slots.contains(where: { $0.id == path }) == true { slotEntities[path] = node }
            guard let model = node as? ModelEntity, let component = model.model else { continue }
            if path == "/Human" { recordingModel = model }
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
        if let captureScene {
            guard slotEntities.count == captureScene.slots.count, tracks.count == captureScene.slots.count else {
                throw ExportPlayerError.invalid("The scene does not have one playable rig for each body slot.")
            }
            duration = captureScene.duration
            if let data = captureScene.audio { audio = try AVAudioPlayer(data: data) }
            seek(to: 0)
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
        exactSeekRequest = nil
        time = min(max(seconds, 0), duration)
        if let recording, let rig {
            let frame = recording.frame(at: time)
            if sampling == nil, frame == displayedRecordingFrame { return }
            nextFrame = frame
            guard sampling == nil else { return }
            let generation = recordingGeneration
            sampling = Task { [weak self] in
                defer {
                    if self?.recordingGeneration == generation { self?.sampling = nil }
                }
                while let frame = self?.nextFrame, !Task.isCancelled {
                    self?.nextFrame = nil
                    if self?.displayedRecordingFrame == frame { continue }
                    guard let pose = try? await rig.pose(for: recording, frame: frame),
                          !Task.isCancelled, self?.recordingGeneration == generation else { return }
                    if let newer = self?.nextFrame, newer != frame { continue }
                    self?.apply(pose, frame: frame)
                }
            }
            return
        }
        if let captureScene {
            let frame = captureScene.frame(at: time)
            guard frame != sceneFrame else { return }
            sceneFrame = frame
            updateSceneVisibility(captureScene, frame: frame)
        }
        let sampleTime = animationTime
        for track in tracks { track.controller.time = sampleTime }
    }

    /// Show up to the requested number of baked slots with confidence above the cutoff.
    /// Use a cutoff of zero to show every present slot up to the body limit.
    public func setSceneFilters(confidenceCutoff: Float, bodyLimit: Int) {
        guard let captureScene, confidenceCutoff.isFinite else { return }
        let cutoff = min(max(confidenceCutoff, 0), 1)
        let limit = min(max(bodyLimit, 1), captureScene.maximumVisibleBodies)
        guard cutoff != sceneConfidenceCutoff || limit != sceneBodyLimit else { return }
        sceneConfidenceCutoff = cutoff
        sceneBodyLimit = limit
        if let sceneFrame { updateSceneVisibility(captureScene, frame: sceneFrame) }
    }

    private func updateSceneVisibility(_ captureScene: CaptureScene, frame: Int) {
        let visible = captureScene.visibleSlotIDs(at: frame, confidenceCutoff: sceneConfidenceCutoff, bodyLimit: sceneBodyLimit)
        for (id, entity) in slotEntities {
            let enabled = visible.contains(id)
            if entity.isEnabled != enabled { entity.isEnabled = enabled }
        }
    }

    /// Silence the packaged soundtrack while keeping it synchronized with playback.
    public func setSourceAudioMuted(_ muted: Bool) {
        audio?.volume = muted ? 0 : 1
    }

    /// Synchronize optional packaged sound to the same clock after seeking or changing transport.
    public func synchronizeAudio(playing: Bool, discontinuity: Bool = false) {
        guard let audio else { return }
        guard playing, time < audio.duration else {
            if audio.isPlaying { audio.pause() }
            audio.currentTime = min(time, audio.duration)
            return
        }
        if discontinuity || !audio.isPlaying || abs(audio.currentTime - time) > 0.12 { audio.currentTime = time }
        if !audio.isPlaying { audio.play() }
    }

    /// Prepare the replacement pose before changing the active performance.
    public func useRecording(_ motion: RecordedMotion, at seconds: Double = 0) async throws {
        guard seconds.isFinite, let skeleton = mappedSkeleton, let model = recordingModel,
              let meshRig = model.model?.mesh.contents.skeletons.first,
              meshRig.joints.count == skeleton.joints.count,
              model.jointNames == meshRig.joints.map(\.name) else {
            throw ExportPlayerError.invalid("Open a single mapped Rigged USDZ before adding a recording.")
        }
        for (usd, drawable) in zip(skeleton.joints, meshRig.joints) {
            guard usd.parent == drawable.parentIndex, (0..<4).allSatisfy({
                simd_distance(usd.inverseBindTransform[$0], drawable.inverseBindPoseMatrix[$0]) < 0.001
            }) else { throw ExportPlayerError.invalid("The drawable joint order differs from the USD rig.") }
        }
        let request = UUID()
        replacementRequest = request
        let rig = try RecordedRig(skeleton)
        let frame = motion.frame(at: seconds)
        let pose = try await rig.pose(for: motion, frame: frame)
        try Task.checkCancellation()
        guard replacementRequest == request else { throw CancellationError() }
        invalidatePendingPose()
        for track in tracks { track.controller.stop() }
        tracks.removeAll()
        self.rig = rig
        if isShowingRegionColors { setWireframe(false) }
        recording = motion
        time = min(max(seconds, 0), motion.duration)
        duration = motion.duration
        let pelvis = rig.reference[rig.pelvis].columns.3
        let referencePelvis = SIMD3(pelvis.x, pelvis.y, pelvis.z)
        motionBounds = referenceBounds
        motionBounds.formUnion(BoundingBox(min: referenceBounds.min + motion.pelvisMinimum - referencePelvis,
                                           max: referenceBounds.max + motion.pelvisMaximum - referencePelvis))
        apply(pose, frame: frame)
    }

    /// Await the exact recording frame before mounting a prepared replacement character.
    public func seekRecording(to seconds: Double) async throws {
        guard let recording, let rig, seconds.isFinite else {
            throw ExportPlayerError.invalid("Attach a recording before selecting its frame.")
        }
        invalidatePendingPose()
        let request = UUID()
        exactSeekRequest = request
        let frame = recording.frame(at: seconds)
        let pose = try await rig.pose(for: recording, frame: frame)
        try Task.checkCancellation()
        guard exactSeekRequest == request else { throw CancellationError() }
        exactSeekRequest = nil
        time = min(max(seconds, 0), duration)
        apply(pose, frame: frame)
    }

    private func invalidatePendingPose() {
        exactSeekRequest = nil
        sampling?.cancel()
        sampling = nil
        nextFrame = nil
        recordingGeneration = UUID()
    }

    private func apply(_ pose: RecordedRig.Pose, frame: Int) {
        recordingModel?.jointTransforms = pose.joints
        displayedRecordingFrame = frame
        rootOffset = pose.rootOffset
        didPresentRecordingFrame?()
    }

    public func setVisible(_ visible: Bool, partID: String) {
        guard parts.contains(where: { $0.id == partID }) else { return }
        if visible { hiddenParts.remove(partID) } else { hiddenParts.insert(partID) }
        applyAppearance(changedPart: partID)
    }

    public func setWireframe(_ enabled: Bool) {
        guard isWireframe != enabled || isShowingRegionColors else { return }
        isWireframe = enabled
        isShowingRegionColors = false
        applyAppearance()
    }

    /// Display the whole region map. Use setWireframe(false) to return to shaded appearance.
    public func showRegionColors() throws {
        guard !isShowingRegionColors, !materialRegions.isEmpty, let regionGeometry else { return }
        if let regionDisplay {
            try regionDisplay.focus(nil, in: regionGeometry)
        } else {
            let display = try RegionColorsDisplay(geometry: regionGeometry)
            display.entity.transform = Transform(matrix: simd_inverse(originalRootTransform) * regionGeometry.worldTransform)
            entity.addChild(display.entity)
            regionDisplay = display
        }
        isWireframe = false
        isShowingRegionColors = true
        applyAppearance()
    }

    public func focusMaterialRegion(_ id: String?) throws {
        guard isShowingRegionColors, let regionGeometry, let regionDisplay else { return }
        if let id {
            guard let index = regionGeometry.regions.firstIndex(where: { $0.id == id }) else { return }
            try regionDisplay.focus(UInt32(index), in: regionGeometry)
        } else {
            try regionDisplay.focus(nil, in: regionGeometry)
        }
    }

    private func applyAppearance(changedPart: String? = nil) {
        let body = RegionColorsGeometry.bodyPath
        let suppressed = isShowingRegionColors ? hiddenParts.union([body]) : hiddenParts
        for surface in surfaces where changedPart.map(surface.ids.contains) ?? true {
            surface.apply(hidden: suppressed, wireframe: isWireframe)
        }
        regionDisplay?.entity.isEnabled = isShowingRegionColors && !hiddenParts.contains(body)
    }

    public var followCenter: SIMD3<Float>? {
        if recording != nil { return referenceBounds.center + rootOffset }
        guard tracks.count == 1, let track = tracks.first, !track.rootOffsets.isEmpty else { return nil }
        let position = min(animationTime / track.interval, Double(track.rootOffsets.count - 1))
        let lower = Int(position)
        let first = track.rootOffsets[lower]
        let next = track.rootOffsets[min(lower + 1, track.rootOffsets.count - 1)]
        return referenceBounds.center + first + (next - first) * Float(position - Double(lower))
    }

    /// Keep the viewport at sourceAspectRatio to preserve the recorded projection.
    public func applySourceCamera(to camera: Entity) {
        if let recording {
            let size = SIMD2<Float>(recording.resolution)
            var lens = PerspectiveCameraComponent()
            lens.fieldOfViewOrientation = .vertical
            lens.fieldOfViewInDegrees = 2 * atan(size.y / (4 * max(size.x, size.y))) * 180 / .pi
            lens.near = 0.01
            lens.far = 1_000_000
            camera.components.remove(OrthographicCameraComponent.self)
            camera.components.set(lens)
            camera.setTransformMatrix(Transform(translation: -recording.origin).matrix, relativeTo: entity.parent)
            return
        }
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
        sampling?.cancel()
        for track in tracks { track.controller.stop() }
        entity.removeFromParent()
        audio?.stop()
        scopedURL?.stopAccessingSecurityScopedResource()
    }
}
