# Handoff for the Swift USDZ player

Updated November 28, 2026 in MessCharacterCreatorApp on main, starting at dc46aa6.

## Objective and definition of done

Deliver the runnable examples in the [player plan](../todos/USDZ_PLAYER_EXAMPLES_PLAN.md). The first milestone opens loose rigged and baked USDZs through a reusable Swift API and the native example app. The Lucius body can be hidden and restored while its fitted Skeleton animates through wireframe and shaded modes.

## Current bounded milestone

All five examples run in the native app and through the Swift package. The published [example index](../../../README.md) links to the Swift entry points and producer specifications.

## Scope and authorization

The user authorized beginning implementation. Keep sample media local as previously requested. Preserve the starter project and its unrelated staged Xcode user state.

## Repository state and decisions

The starter project is integrated with the root `CharacterExportPlayer` package. The package reads USD paths and authored display names with the pinned MessUSDZImportKit reader and owns the RealityKit entity, material bindings, animation controllers and file access. Each SwiftUI window owns a main-actor view model. The supplied Xcode user-state files remain staged separately from the implementation.

## Verification

- Build from the repository root using Xcode 26.3. `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project MessCharacterExampleApp/MessCharacterExampleApp.xcodeproj -scheme MessCharacterExampleApp -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath "$HOME/Library/Caches/MessCharacterCreatorApp/player-266f/Xcode" CODE_SIGNING_ALLOWED=NO build` passed. The built app opened the supplied timeline USDZ through Launch Services and displayed a window titled **Lucius 01**.
- `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swift test --scratch-path "$HOME/Library/Caches/MessCharacterCreatorApp/player-266f/SwiftPM" --filter meshesSharingAMaterialHaveIndependentVisibility` passed one test. The fixture checks independent wireframe and visibility on equally labelled meshes sharing a material.
- An independent SwiftPM consumer opened Lucius, Parthena, Prudence, and Rebecca. RealityKit snapshots show Lucius’s Skeleton alone at two different playhead positions and in wireframe. The restored shaded frame at the same time was byte-identical to the original. Logs and images are in the checkout cache under `consumer-final.log`, `app-final.log`, and `tests.log`.
- The real scene exposed 16 mesh paths in four animated slots. Slot 4’s confidence was 0.34541303 at frame 54, absent for frames 55–61 and 0.49677134 at frame 62. A temporary version 1 derivative with a generated two-second audio track passed play, pause, seek and loop checks. The local original is a silent version 2 scene.

- The recording check drove the app view model with Parthena and Prudence, sampled both at frame 570, and verified their pelvis positions against coordinates calculated independently from the file bytes. Both cameras had the same transform and 28.07249° vertical field of view. Frames 526–528 held the previous pose. Live and paused swaps preserved each Human’s hidden parts and the window’s display mode.
- The final Xcode app build passed. Launch Services opened the local four-body USDZ in a new instance of the built app, which displayed its authored scene title. RealityKit snapshots verified the projected Frame All fit, both camera modes and scene shading. The native transport and the standalone consumer used zero-based frame entry for the checks.
- The whole SwiftPM suite passed three tests, including both scene versions. The Swift snippets in all three example guides compiled in a separate SwiftPM consumer. All 57 local documentation links and headings resolved. Final logs in the checkout cache include `all-app.log`, `all-tests.log`, `guides-build.log`, `motion-final.log`, `scene-camera-final.log`, `audio-final.log`, `scene-app-smoke.log` and `baked-rigged-final.log`.

## Remaining verification inputs

A single-Human bake from the same recording and character would allow a direct frame-by-frame comparison with Creator’s baked output. The available timeline bake comes from a different performance. The supplied MOCAP SCENE is silent, so the audio check used a temporary version 1 scene with a generated soundtrack. The sample media and verification artifacts remain local.
