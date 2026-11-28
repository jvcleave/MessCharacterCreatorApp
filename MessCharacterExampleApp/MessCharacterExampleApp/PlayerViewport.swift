import AppKit
import CharacterExportPlayer
import RealityKit
import SwiftUI

@MainActor
struct PlayerViewport: NSViewRepresentable {
    let player: CharacterPlayer
    let controls: PlayerViewModel

    func makeNSView(context: Context) -> Viewport {
        let view = Viewport(frame: .zero)
        view.environment.background = .color(.init(white: 0.15, alpha: 1))
        view.controls = controls
        view.stage.addChild(view.camera)
        view.scene.anchors.append(view.stage)
        controls.updateViewportCamera = { [weak view] in view?.updateCamera() }
        return view
    }

    func updateNSView(_ view: Viewport, context: Context) {
        if view.mounted !== player {
            view.mounted?.didPresentRecordingFrame = nil
            view.mounted?.entity.removeFromParent()
            view.mounted = player
            view.stage.addChild(player.entity)
            player.didPresentRecordingFrame = { [weak view] in
                if view?.controls?.follow == true { view?.updateCamera() }
            }
        }
        view.updateCamera()
    }

    static func dismantleNSView(_ view: Viewport, coordinator: ()) {
        view.mounted?.entity.removeFromParent()
        view.mounted?.didPresentRecordingFrame = nil
        view.mounted = nil
        view.stage.removeFromParent()
        view.scene.anchors.removeAll()
    }

    final class Viewport: ARView {
        weak var controls: PlayerViewModel?
        weak var mounted: CharacterPlayer?
        let stage = AnchorEntity(world: .zero)
        let camera = Entity()

        override func layout() {
            super.layout()
            updateCamera()
        }

        func updateCamera() {
            guard let controls, let mounted, bounds.width > 0, bounds.height > 0 else { return }
            if controls.sourceCamera, mounted.hasSourceCamera {
                mounted.applySourceCamera(to: camera)
                return
            }
            let follows = controls.follow && mounted.followCenter != nil
            let frame = follows ? mounted.referenceBounds : mounted.motionBounds
            let center = follows ? mounted.followCenter ?? frame.center : frame.center
            let radius = max(simd_length(frame.extents) * 0.5, 0.001)
            let target = center + SIMD3(0, Float(controls.lift) * frame.extents.y, 0)
            let yaw = Float(controls.yaw * .pi / 180)
            let tilt = Float(controls.tilt * .pi / 180)
            let direction = SIMD3(sin(yaw) * cos(tilt), sin(tilt), -cos(yaw) * cos(tilt))
            var projection = OrthographicCameraComponent()
            projection.scaleDirection = .vertical
            let aspect = Float(bounds.width / bounds.height)
            let half = frame.extents * 0.5
            let width = abs(cos(yaw)) * half.x + abs(sin(yaw)) * half.z
            let depth = abs(sin(yaw)) * half.x + abs(cos(yaw)) * half.z
            let height = abs(cos(tilt)) * half.y + abs(sin(tilt)) * depth
            projection.scale = max(width / aspect, height, 0.001) / (0.9 * Float(controls.zoom))
            projection.near = max(radius * 0.01, 0.0001)
            projection.far = radius * 8
            camera.components.remove(PerspectiveCameraComponent.self)
            camera.components.set(projection)
            camera.look(at: target, from: target + direction * radius * 3, relativeTo: stage)
        }

        override func mouseDragged(with event: NSEvent) {
            guard let controls, !controls.sourceCamera else { return }
            controls.yaw = (controls.yaw + event.deltaX * 0.4).remainder(dividingBy: 360)
            controls.tilt = min(max(controls.tilt + event.deltaY * 0.4, -85), 85)
        }

        override func scrollWheel(with event: NSEvent) {
            guard let controls, !controls.sourceCamera else { return }
            if event.modifierFlags.contains(.shift) {
                controls.lift = min(max(controls.lift + Double(event.scrollingDeltaY) * 0.01, -2), 2)
            } else {
                controls.zoom = min(max(controls.zoom * exp(Double(event.scrollingDeltaY) * 0.015), 0.2), 5)
            }
        }
    }
}
