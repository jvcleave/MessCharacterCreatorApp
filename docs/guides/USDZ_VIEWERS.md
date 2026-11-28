# Open a USDZ export in Swift

Open `MessCharacterExampleApp/MessCharacterExampleApp.xcodeproj` in Xcode 26.3 and run the **MessCharacterExampleApp** scheme on Apple silicon, macOS 15.8 or later. Choose **USDZ Viewer**, then select an included model or choose **Import USDZ…** (Command-O). Rigged, Baked Animation, and MOCAP SCENE USDZs share the sidebar. A Rigged USDZ opens in its reference pose. Baked Animation and MOCAP SCENE USDZs open paused at their first frame with playback controls. Each window has its own player. You can also add the repository’s **CharacterExportPlayer** Swift package product to a macOS app.

When you open a MOCAP SCENE in **USDZ Viewer**, the inspector shows the body slots and the transport offers frame entry. The **Motion Capture Scene** demo opens the included scene to show these controls. [MOCAP SCENE guide](MOCAP_SCENE.md)

## Rigged USDZ

Open Parthena. In **Parts**, uncheck **Tank top 01** and orbit with a drag. Switch to **WIREFRAME**, then return to **SHADED** and check the top to restore its original material. Use the scroll wheel to zoom and Shift-scroll to lift the view. **Frame All** restores the fit and **Reset View** also restores the opening angle.

Select **REGION COLORS** beside **WIREFRAME** to see all 22 of Parthena’s material regions in solid colors with outlined boundaries. Use the **Material Regions** key to match names to colors. Choose a name to emphasize its outline, then choose it again to clear the emphasis. Orbit to see the back, or use **Parts** to reveal areas covered by accessories. Select **SHADED** to restore the imported appearance. The mode is available on Rigged USDZs with verified Creator body regions. [USDZ material regions specification](specifications/EXPORT_FORMATS.md#usdz-material-regions)

The package returns the original mesh path and display name for each part. Keep the player alive while its entity is mounted. This example accepts the file URL from your picker and an anchor already attached to your RealityKit scene.

```swift
import CharacterExportPlayer
import Foundation
import RealityKit

@MainActor
func showRiggedHuman(_ url: URL, on anchor: AnchorEntity) async throws -> CharacterPlayer {
    let player = try await CharacterPlayer.open(url)
    anchor.addChild(player.entity)
    for part in player.parts {
        print(part.name, part.id)
    }
    if let shirt = player.parts.first(where: { $0.name == "Tank top 01" }) {
        player.setVisible(false, partID: shirt.id)
    }
    return player
}
```

Use a part’s path for subsequent actions on that export. Several meshes can share a display name. The example app supplies native controls and shows the producer’s labels. [App source](../../MessCharacterExampleApp/MessCharacterExampleApp/ContentView.swift)

## Baked Animation USDZ

Open **Motion Clip Timeline.usdz**, press Play, and uncheck **body**. The fitted Skeleton continues the performance. Pause or drag the transport slider to inspect a pose. **Follow Character** keeps the moving Human in view. Exports with an embedded Source Camera also offer the authored camera at its source aspect ratio.

```swift
@MainActor
func showBakedHuman(_ url: URL, on anchor: AnchorEntity) async throws -> CharacterPlayer {
    let player = try await CharacterPlayer.open(url)
    anchor.addChild(player.entity)
    player.seek(to: player.duration / 2)
    player.setWireframe(true)
    return player
}
```

For continuous playback, supply elapsed seconds to `seek(to:)` from one playback clock. The app implements play, pause, loop, and seek in its [view model](../../MessCharacterExampleApp/MessCharacterExampleApp/PlayerViewModel.swift). Select sample exports in the model sidebar.
