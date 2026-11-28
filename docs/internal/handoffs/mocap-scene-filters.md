# MOCAP SCENE playback filters

Started November 28, 2026 EST on `main` at `a590e24`.

## Objective and definition of done

Expose Creator's Confidence and Bodies controls when a MOCAP SCENE is mounted. Adjusting either control changes which bodies render at the current frame. Seeking and playback apply the same filters while retaining per-part visibility.

## Current bounded milestone

Add the filters to the shared scene inspector in USDZ Viewer and the Motion Capture Scene demo. Verify scene playback and paused adjustments with the included scene.

## Scope and decisions

Creator's detector-only selection uses a strict confidence cutoff and lists the highest-confidence detections first. The USDZ already contains those slots in rank order. Apply the controls to the baked slots, start with all authored bodies, and treat zero confidence cutoff as unfiltered. Cap Bodies at the number of baked slots.

CaptureScene filters the baked slot IDs and CharacterPlayer applies them on frame changes and on filter edits. The shared inspector binds both sliders through PlayerViewModel.

## Verification

- `xcodebuild -project MessCharacterExampleApp/MessCharacterExampleApp.xcodeproj -scheme MessCharacterExampleApp -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath "$HOME/Library/Caches/MessCharacterCreatorApp/player-266f/Xcode" -disableAutomaticPackageResolution -skipPackageUpdates build` passed using the existing Xcode package checkout directory. The checkout cache contains `mocap-scene-filters-build.log`.
- `xcrun swift test --scratch-path "$HOME/Library/Caches/MessCharacterCreatorApp/player-266f/SwiftPM" --filter 'captureSceneReadsScoresAndValueBlocks|sceneFiltersUsePresentSlotsInBakedRankOrder'` passed. The checkout cache contains `mocap-scene-filters-tests.log`.
- An isolated app view-model check opened the included four-body scene in both viewers. It verified same-frame cutoff and body-limit changes while paused, filtering during playback, baked presence after seeking, and retained part settings. The result is in `Diagnostics/mocap-scene-filters.log`.
- `git diff --check` passed and the changed documentation links resolved.
