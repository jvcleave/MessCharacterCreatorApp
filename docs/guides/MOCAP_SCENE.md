# Play a MOCAP SCENE USDZ

In Creator’s Motion Capture Session, choose **Actions → Export → Export USD Scene**. Choose **Motion Capture Scene** in MessCharacterExampleApp to try the included scene. To add your own export, choose **Import USDZ…** in **USDZ Viewer** or **Motion Capture Scene**. The scene opens in the current viewer with **Source Camera** selected when present. Play or scrub the shared timeline. Body slots start collapsed. Expand a **Body Slot** to see its meshes and its detection confidence or **Absent** at the displayed time.

In **MOCAP Bodies**, raise **Confidence** to show only present bodies with scores above the cutoff. For scenes with multiple baked slots, **Bodies** limits how many eligible performers appear at once, up to 48. The controls start at zero confidence and the baked slot count capped at 48. They update the scene while it is paused or playing. In Swift, call `player.setSceneFilters(confidenceCutoff: 0.2, bodyLimit: 2)` to apply a cutoff of 0.20 and show up to two bodies.

For the supplied four-body scene, expand **Body Slot 4** and hide **Skeleton**. Enter **54**, **55**, then **62** in the **Frame** field, pressing Return after each. The slot disappears at frame 55 and returns at frame 62 with its Skeleton still hidden. Another slot’s Skeleton remains visible. Change **SHADED** to **WIREFRAME** or turn off **Source Camera** while playing to inspect the scene.

```swift
import CharacterExportPlayer
import Foundation
import RealityKit

@MainActor
func showScene(_ url: URL, on anchor: AnchorEntity) async throws -> CharacterPlayer {
    let player = try await CharacterPlayer.open(url)
    guard let scene = player.captureScene else {
        throw ExportPlayerError.invalid("Choose a MOCAP SCENE USDZ.")
    }
    anchor.addChild(player.entity)
    player.seek(to: 62 / scene.frameRate)
    for slot in scene.slots {
        let confidence = scene.confidence(of: slot.id, at: player.time)
        print(slot.number, confidence as Any, slot.parts.map(\.name))
        if slot.number == 4, let anatomy = slot.parts.first(where: { $0.name == "Skeleton" }) {
            player.setVisible(false, partID: anatomy.id)
        }
    }
    return player
}
```

Use the slot’s USD path as its identity. In a detector-only capture a slot follows confidence rank, so the person occupying it can change between frames. In a tracked capture a slot follows one authored track, and the full timeline can contain more than 48 slots. Each slot’s part overrides persist while that slot is absent. [Scene specification](specifications/MOCAP_SCENE_EXPORT_SPEC.md)

## Transport and source audio

Use **Mute** next to **Loop** to silence the packaged soundtrack while playback continues. The toggle is enabled when the scene includes source audio. In Swift, call `player.setSourceAudioMuted(true)` to mute and pass `false` to restore sound.

Drive all slots from one clock. After each `player.seek(to: seconds)`, call `player.synchronizeAudio(playing: isPlaying)`. Pass `discontinuity: true` when starting playback, scrubbing, or wrapping around the loop. On pause, call `player.synchronizeAudio(playing: false)`. The audio stops at its own end if the recording continues. `player.hasSourceAudio` reports whether the export includes the packaged soundtrack. The same transport works on silent scenes. [App transport](../../MessCharacterExampleApp/MessCharacterExampleApp/PlayerViewModel.swift)
