# Handoff for the Swift USDZ player

Updated November 28, 2026 in MessCharacterCreatorApp on main, starting at dc46aa6.

## Objective and definition of done

Deliver the runnable examples in the [player plan](../todos/USDZ_PLAYER_EXAMPLES_PLAN.md). The first milestone opens loose rigged and baked USDZs through a reusable Swift API and the native example app. The Lucius body can be hidden and restored while its fitted Skeleton animates through wireframe and shaded modes.

## Current bounded milestone

The rigged and baked viewer milestone is complete. The next bounded milestone is example 3, applying recorded CoMotion to one mapped rig.

## Scope and authorization

The user authorized beginning implementation. Keep sample media local as previously requested. Preserve the starter project and its unrelated staged Xcode user state.

## Repository state and decisions

The starter project is integrated with the root `CharacterExportPlayer` package. The package reads USD paths and authored display names with the pinned MessUSDZImportKit reader and owns the RealityKit entity, material bindings, animation controllers and file access. Each SwiftUI window owns a main-actor view model. The supplied Xcode user-state files remain staged separately from the implementation.

## Verification

- Build from the repository root using Xcode 26.3. `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project MessCharacterExampleApp/MessCharacterExampleApp.xcodeproj -scheme MessCharacterExampleApp -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath "$HOME/Library/Caches/MessCharacterCreatorApp/player-266f/Xcode" CODE_SIGNING_ALLOWED=NO build` passed. The built app opened the supplied timeline USDZ through Launch Services and displayed a window titled **Lucius 01**.
- `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swift test --scratch-path "$HOME/Library/Caches/MessCharacterCreatorApp/player-266f/SwiftPM" --filter meshesSharingAMaterialHaveIndependentVisibility` passed one test. The fixture checks independent wireframe and visibility on equally labelled meshes sharing a material.
- An independent SwiftPM consumer opened Lucius, Parthena, Prudence, and Rebecca. RealityKit snapshots show Lucius’s Skeleton alone at two different playhead positions and in wireframe. The restored shaded frame at the same time was byte-identical to the original. Logs and images are in the checkout cache under `consumer-final.log`, `app-final.log`, and `tests.log`.
- A preliminary four-slot scene check found 16 mesh paths, a Source Camera and playable per-slot tracks. The full scene milestone also requires named slot grouping, recorded presence and confidence, and optional audio synchronization.

## Remaining issues and next exact action

For example 3, open the supplied v3 recording through CMData and validate the mapped Rigged USDZ against the existing MessScene retargeting behavior. Use frame 570 at 19 seconds as the first paused-pose check. The source media stays outside Git.
