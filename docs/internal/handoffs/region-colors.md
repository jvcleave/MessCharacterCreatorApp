# Region Colors in USDZ Viewer

Updated November 28, 2026 Eastern time in MessCharacterCreatorApp. Implementation started at `a590e24` and integrated after `b0caf90`.

## Objective and definition of done

Open Parthena in USDZ Viewer and choose **REGION COLORS** beside **Wireframe**. All 22 verified regions receive solid fills and outlines together. The inspector identifies their colors and lets the user emphasize a boundary. Shaded appearance and whole-part visibility work when switching display modes.

## Current bounded milestone

The USDZ Viewer region overview for tagged Rigged USDZs is complete. The bundled sample and mode switching passed verification.

## Scope and authorization

The user approved the region overview after discussion. This is scoped to MessCharacterCreatorApp. An isolated worktree preserves concurrent MOCAP SCENE inspector and player edits in the main checkout.

## Repository state and decisions

The current pinned importer exposes verified triangle ordinals. Parthena and Prudence contain region tags. Prepare the colored body and shared edges from the same verified geometry, then mount them in the existing viewer for the region display mode.

The player and inspector now support a full region map, boundary emphasis, and display-mode switching. The package builds matching outlines from shared edges, welding coincident positions across UV seams. The SwiftUI picker shows the mode only when a verified rest-pose region map is available.

## Verification

`/usr/bin/usdcat` confirmed Parthena carries 22 `creatorRegions` subsets including `skin.face`, Prudence carries 21, and Rebecca carries none.

The checkout cache is `/Users/jvcleave/Library/Caches/MessCharacterCreatorApp/region-colors`.

- `xcrun swift test --scratch-path "$region_cache/SwiftPM" --filter 'regionOutlinesCrossUVSeamsWithoutDuplicatingSharedEdges|meshesSharingAMaterialHaveIndependentVisibility'` passed both checks.
- `xcodebuild -project MessCharacterExampleApp/MessCharacterExampleApp.xcodeproj -scheme MessCharacterExampleApp -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath "$region_cache/Xcode" -disableAutomaticPackageResolution -skipPackageUpdates CODE_SIGNING_ALLOWED=NO build` passed.
- The external `Diagnostics/verify-region-colors` probe opened Parthena, Prudence, and Rebecca through the app view model and mounted the actual viewport and inspector. It verified region counts, Face emphasis, orbit, body visibility, Wireframe and Shaded. The restored Shaded image matched the initial capture byte for byte. The probe log is `Diagnostics/runtime.log`, and `Diagnostics/region-colors-window.png` shows the control and color key.

## Remaining issues and next exact action

The milestone is complete. Open Parthena in **USDZ Viewer** and choose **REGION COLORS** to see the overview.
