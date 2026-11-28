# Swift USDZ player examples

**Status** — Proposed implementation, November 28, 2026. The local checkout has a starter macOS `MessCharacterExampleApp` project. The five examples and the playback library described here are planned.

A Swift developer should be able to open a Creator export in their own app, discover its parts, and control what is drawn while the character moves. Give each example a short, readable Swift entry point. Share the player, viewport, parts inspector, and camera controls. Each example should accept the same loose files a Creator user can share with another developer.

## Examples and acceptance checks

| Example | Inputs | Observable result |
| --- | --- | --- |
| 1. Rigged USDZ viewer | Character 1, exported as Rigged USDZ | Open the Human in its authored reference pose. List its exported parts, hide and restore a garment, switch between Shaded and Wireframe, and orbit the result. |
| 2. Baked Animation USDZ viewer | One single-Human Baked Animation USDZ | Discover the embedded animation from the file alone. Play, pause, seek, and loop it. Toggle a named part and change shading during motion. The playhead continues, root travel is applied once, and restoring the part restores its authored appearance. |
| 3. Rigged USDZ with recorded motion | Character 1 and `frames.bin` | Validate the model’s CoMotion joint map and drive the Human using the recording’s poses, timing, and placement. Compare a paused frame in Source Camera with the corresponding single-Human bake when both come from the same capture. |
| 4. Swap characters during recorded motion | Characters 1 and 2, both mapped Rigged USDZs, and the same `frames.bin` | While the recording plays, switch to Character 2. Its first displayed pose matches the current recording time and placement. Camera, display mode, and transport carry through. Switch back and Character 1 remembers its hidden parts. Repeat the swap while paused at a known frame. |
| 5. MOCAP SCENE USDZ viewer | A scene from Motion Capture Session → Actions → Export → Export USD Scene | Open the scene in Source Camera and play every exported rig on one timeline. Hide a part in one slot while the same part remains visible in another. Seek across a slot’s disappearance and reappearance. Show the slot’s presence and recorded confidence. Play the packaged source audio in sync when included. |

## Parts, display, and cameras

- **Parts.** Enumerate exported meshes, including body, clothing, hair, accessories, and fitted Skeleton or Nerves when present. Use the exported display name as the label and the asset plus USD prim path as identity. Scope scene parts to the owning slot. The same labels can occur on different meshes. Honor the exported body visibility and topology. Hiding clothing reveals only the geometry included beneath it.
- **Live display.** Apply visibility immediately during playback and while paused. A hidden part stays hidden in both Shaded and Wireframe. Returning to Shaded restores original material bindings, textures, cutouts, and opacity, including a translucent Skeleton. Keep animation bindings and the playhead active through these changes.
- **Free camera.** Use Creator’s pan, tilt, lift, zoom, Frame All, and Reset View behavior. Offer Follow Character when tracking a moving Human. Save the free-camera view while using Source Camera and restore it on return. [Creator camera controls](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/MessCharacterCreator/MessCharacterCreator/Presentation/CharacterPreviewCameraControls.swift)
- **Source Camera.** Use the authored camera when a bake or scene provides one. For `frames.bin`, reconstruct Creator’s projection from the encoded image dimensions and the same placement origin as the performance. Preserve the recording’s aspect ratio when the window resizes. A Rigged USDZ without capture calibration opens in free camera. [Camera and placement contract](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/EXPORT_FORMATS.md#source-camera)

## Playback and reuse

Use the supplied Xcode target as the example app. Put reusable playback code in a Swift package consumable from another app in a standalone checkout. Expose loading, part enumeration and visibility, display mode, cameras, transport, and model selection through the same API the examples call. Keep one native SwiftUI view model for shared player interactions. Adopt Swift 6 with nonisolated defaults and explicitly isolate UI owners when implementation starts. The starter project currently uses Swift 5 language mode and default MainActor isolation. [Player implementation guidance](../architecture/IMPLEMENTATION_GUIDANCE.md)

**USDZ rendering.** Start with the RealityKit loading, mounting, sampling, and teardown from Creator’s Export Session viewer. It receives an animation expectation from the job and finds one playable target. Loose files need animation discovery, and a scene needs one binding per animated slot. RealityKit can combine several skinned surfaces into one model. First prove that a USD mesh path can address the intended drawable part without breaking its skin binding or hiding another part that shares a material. Evaluate the existing USDZ importer’s part and binding data for that mapping. [Creator USDZ preview](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/MessCharacterCreator/MessCharacterCreator/Rendering/USDZPreviewScene.swift) and [mapped USDZ inspection](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/Sources/MessCharacterCreatorKit/Export/CharacterRiggedUSDZ.swift)

**Recorded motion and model swaps.** One clock owns the recording and selected frame. Each Human supplies its own joint map, bind pose, surfaces, and visibility choices. Use the same recorded pose and camera-space placement for either rig. Preserve the time slots for empty or failed frames. Use Creator’s single-Human selection and pose-hold rules for comparisons with its bake. Prepare the replacement rig before presenting it, retain the current character during preparation, and discard superseded replacements. MessScene’s MOCAP CHARACTER is the reference for a live model change and remembered part settings. [MessScene model and parts behavior](https://github.com/jvcleave/MessSceneApp/blob/9f1f4867d441cae2555ca09a8e7fdf85a06be5a3/docs/guides/BODY_MESH.md) and [Creator’s single-Human bake rules](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/EXPORT_FORMATS.md#animation-and-comotion-joint-map)

**Scene playback.** Drive every slot from stage time. Combine its authored presence with the user’s per-part visibility. Read confidence at the recorded frame and display it only when the slot is present. Detector-only slots follow confidence rank, so label them by slot. Version 2 uses `mocap:` attributes for capture metadata, and version 1 uses `comotion:`. Support both spellings for USDZ Source Camera resolution. Sample optional audio from the same playhead on play, pause, seek, and loop. [MOCAP SCENE specification](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/todos/MOCAP_SCENE_EXPORT_SPEC.md)

## Samples and verification

### Supplied USDZs

On November 28, 2026, the local sample folder (`~/Documents/USDZ`) contained the five exports below, totaling 101,448,809 bytes. USD stage inspection confirmed the contents, and all five passed `usdchecker --arkit --strict`. The three Rigged USDZs each have 53 joints and a version 1 CoMotion map. For published samples, preserve the embedded credits and record the Creator revision and export options when available. Keep private examples local.

| Export | Example | What to exercise |
| --- | --- | --- |
| `Parthena.usdz` | 1, 3, 4 · Character 1 | Five meshes. Hide **Tank top 01**, switch to Wireframe, then restore the top. Use this visibility choice when swapping back to Parthena. |
| `Prudence.usdz` | 1, 4 · Character 2 | Nine meshes. Toggle **Male trilby hat** or **Microphone** independently. Switch back to Prudence and check its own selections. |
| `Rebecca 01.usdz` | 1 · additional rig | The body mesh is omitted. List and toggle the fitted **Skeleton**, wings, and individual Nerves meshes on the same rig. |
| `Motion Clip Timeline.usdz` | 2 · single-Human bake | **Lucius 01** has a roughly 5.37-second animation with two meshes, **body** and **Skeleton**. Hide the body to see the fitted Skeleton continue moving. Use free camera for this file. |
| `Mocap Scene.usdz` | 5 · baked scene | Version 2 scene with four animated slots, 1,257 frames at 30 fps, and a 640 × 1138 Source Camera. At USD time code 11 all four slots are present. Hide **Skeleton** on `Mesh_04`, then scrub from 54 through 62. That slot disappears at 55 and returns at 62 with its part override intact. |

### Supplied recorded motion

`frames.bin` in the same sample folder supplies examples 3 and 4. The CoMotion v3 recording contains 1,126 frames at 30 fps, with a 576 × 1024 source image. Its first sample is at 0 seconds and its last at 37.5 seconds. Inspection verified the frame index, all record boundaries, and the rotations for all 1,237 detections against the [recorded motion layout](../../guides/EXPORT_FORMATS.md). All frames decoded, including five frames with zero detections.

Use Parthena for recorded playback. Pause at zero-based frame 570 (19 seconds), which has one detection, and switch to Prudence to check the same pose, placement, and Source Camera framing on both rigs. Repeat the swap during playback. Frames 526–528 have no detection above Creator’s 0.20 cutoff and provide a short interval for checking that the previous pose holds while the clock advances.

The five USDZs and this recording supply inputs for all five examples. A single-Human bake of Parthena from this recording would add a direct comparison for pose and Source Camera. The supplied timeline bake has no embedded camera, and the supplied MOCAP SCENE has no packaged audio. An audio-bearing scene would cover the optional synchronization check.

### Playback checks

1. **Rigged and baked viewers.** Prove part identity first on the moving Lucius 01. Hide the body, switch to Wireframe, restore Shaded and the body, and confirm the animation continues. Then verify the same inspector on Parthena’s tank top, including paused redraws. Verify a separate Swift target can open the sample and toggle a part through the playback API.
2. **Recorded motion and swapping.** Validate the archive and map with small deterministic fixtures. With matching supplied files, compare pose, root placement, and Source Camera framing at the first, middle, and last usable frames. Swap both ways while playing and paused. Confirm that selecting a second rig never rewinds the recording or publishes a pose from the previous rig on it.
3. **Scene viewer.** Advance two animated slots together. Toggle a part on one, switch cameras and display modes, then scrub across an absence. Verify that slot placement, visibility overrides, confidence, and any audio agree with the selected time.
4. **Developer guides and specs.** Publish a guide for each example under `docs/guides/` linking to its runnable Swift entry point. Publish the matching, revision-identified Creator format specifications alongside those guides. Keep Creator as the contract owner and reconcile writer behavior when updating the published specs, including exported Nerves geometry. Start from the [export format references](../../guides/EXPORT_FORMATS.md).
