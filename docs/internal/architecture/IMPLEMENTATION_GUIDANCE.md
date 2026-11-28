# Player implementation guidance

## SwiftUI and MVVM

Use native SwiftUI for the example screens. Follow Creator's camera and transport behavior and MessScene's live model and part selection. Views own layout, focus, and local gestures. A `@MainActor @Observable` view model owns semantic actions, display rows, enablement, and loading or error state. Prepare part rows when the asset or selection changes. Represent each row with its stable identity within that asset. Keep file reads, rig traversal, and frame sampling out of view bodies. Keep fast-changing render data outside broad Observation. [Creator SwiftUI and MVVM rules](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/IMPLEMENTATION_GUIDANCE.md#swiftui-and-mvvm)

## Engine and rendering

Dependencies point inward from the view through the view model to the playback API. Engines operate independently of SwiftUI and return immutable Sendable results. Give each mutable resource one owner. Load files, parse stage metadata, and prepare poses on a worker. Keep framework-bound display objects on their required actor. A narrow renderer or presenter owns live entities, controllers, textures, buffers, and GPU submission. Follow Creator’s Swift conventions when adding code. [Engine isolation](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/CHARACTER_CREATOR_ARCHITECTURE.md#engine-isolation-and-callbacks) and [Swift conventions](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/IMPLEMENTATION_GUIDANCE.md#swift-conventions)

## Scheduling and resource lifetime

Keep the recording clock, selected model, user visibility overrides, and camera state independent. Allow one active live frame request and keep the newest pending request. A completed frame may publish only while its asset and rig are compatible. Replacing a model invalidates stale loads and samples. A visibility or camera change while paused requests a redraw. Reuse compatible meshes and textures across display changes. On close or replacement, release controllers and file access and let in-flight GPU work finish before reusing resources. [Scheduling contracts](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/CHARACTER_CREATOR_ARCHITECTURE.md#scheduling-contracts) and [renderer lifetime](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/CHARACTER_CREATOR_ARCHITECTURE.md#rendering-and-resource-lifetime)

## Files and failures

Keep user-selected or security-scoped URLs accessible for the lifetime of framework reads. Route managed file operations through their owner. Use async throwing operations, check cancellation during large reads or preparation, and return actionable errors for a missing, malformed, or incompatible input. Verify exported bindings and versioned metadata against the producer contract. Keep sample-media checks separate from ordinary package tests. [Creator file access rules](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/IMPLEMENTATION_GUIDANCE.md#managed-file-access)


## Player integration

`RecordedMotion` owns the validated archive and frame-selection index. It can be shared across Humans. Each `CharacterPlayer` owns one renderable rig, its current pose, material bindings and visibility overrides. The window clock remains in the view model. An incoming character samples that clock before the viewport exchanges entities.

For MOCAP SCENE, the pinned OpenUSD reader supplies meshes and camera data. Its in-process native bridge also composes the layer for reading Creator’s versioned capture properties. `CaptureScene` exposes the slot paths, parts and confidence at recorded times. Update the canonical layer reader and its version fixtures when adopting a producer change. The player applies presence to the slot entity, preserves per-part overrides and synchronizes packaged audio with the window clock.
