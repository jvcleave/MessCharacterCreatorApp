# Play recorded motion and swap Humans

## Play a recording

In **MessCharacterExampleApp**, choose **MOCAP CHARACTER SWAP** and select Parthena in the sidebar. The included recording loads automatically. Choose **Open Recording…** to use another take. The viewer opens in **Source Camera** at the recording’s aspect ratio. Press Space to play or pause. Drag the timeline to seek, toggle any named part, or switch between **SHADED** and **WIREFRAME**. Turn off Source Camera to orbit or enable **Follow Character**.

In your own macOS app, pass the two file-picker URLs and a RealityKit anchor to this function. Retain the returned player while it is mounted.

```swift
import CharacterExportPlayer
import Foundation
import RealityKit

@MainActor
func showRecording(human: URL, frames: URL, on anchor: AnchorEntity) async throws -> CharacterPlayer {
    let player = try await CharacterPlayer.open(human)
    let recording = try await RecordedMotion.open(frames)
    try await player.useRecording(recording)
    anchor.addChild(player.entity)
    return player
}
```

Pass elapsed recording seconds to `player.seek(to:)` as your clock advances. The renderer coalesces frame requests. Use `try await player.seekRecording(to: 19)` when the pose must be ready before you display or inspect it. Read `displayedRecordingFrame` for the frame actually applied. To display the recording camera, add your own camera entity to the same anchor, call `player.applySourceCamera(to: camera)`, and fit the viewport to `player.sourceAspectRatio`. The example app shows how to preserve the framing as the window resizes. [Viewport](../../MessCharacterExampleApp/MessCharacterExampleApp/PlayerViewport.swift)

The USDZ supplies the joint map, bind pose, proportions and materials. The player selects the highest-confidence detection strictly above 0.20, retaining archive order for ties. It uses the reference pose before the first accepted detection and holds the most recent pose across subsequent gaps. Each recorded frame retains its time slot. In the local 30 fps example, type **570** in the **Frame** field and press Return to inspect the pose at 19 seconds. Frame numbers start at zero. [Recording specification](specifications/RIG_MOTION_ARCHIVE.md)

## Swap characters

Rigged and Baked Animation USDZs imported in **USDZ Viewer** also appear in the **MOCAP CHARACTER SWAP** sidebar. Choose a Human with a compatible CoMotion joint map. The current recording supplies the motion for either export type.

The **Import USDZ…** picker saves readable USDZs to the shared library. If a saved asset cannot drive the recording, the alert explains the rig requirement. You can view that import in **USDZ Viewer**.

With Parthena selected, hide Parthena’s **Tank top 01**, start playback and select Prudence in the sidebar. Select Parthena to switch back. The clock, camera, and shading continue through the switch. Parthena remembers the hidden top, and Prudence retains its own visibility choices.

Prepare both players with the same `RecordedMotion`. Keep the existing player mounted during preparation. This example receives two prepared players and returns the one your clock should drive next.

```swift
@MainActor
func swapCharacter(from current: CharacterPlayer, to next: CharacterPlayer,
                   on anchor: AnchorEntity) async throws -> CharacterPlayer {
    guard let motion = current.recording, next.recording === motion else {
        throw ExportPlayerError.invalid("Attach the same recording to both characters.")
    }
    repeat {
        try await next.seekRecording(to: current.time)
    } while next.displayedRecordingFrame != motion.frame(at: current.time)
    next.setWireframe(current.isWireframe)
    current.entity.removeFromParent()
    anchor.addChild(next.entity)
    return next
}
```

Keep the two players alive to retain each character’s parts. Assign the result to the active player on the main actor. Subsequent ticks read that active player. The app also cancels a pending character load when the user picks another file. [View model](../../MessCharacterExampleApp/MessCharacterExampleApp/PlayerViewModel.swift)
