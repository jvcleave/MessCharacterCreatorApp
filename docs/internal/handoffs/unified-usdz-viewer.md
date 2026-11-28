# Unified USDZ Viewer

Started November 28, 2026 EST on `main` at `814cc3a`.

## Objective and definition of done

Open Rigged and Baked Animation USDZs through one home screen destination. Both formats appear in the same sidebar. A Rigged USDZ opens without transport, and a Baked Animation USDZ opens paused at frame zero with transport.

## Current bounded milestone

Replace the two single-Human destinations with **USDZ Viewer** and verify import, selection, and playback through the app view model using an isolated library.

## Scope and authorization

Implement the requested viewer in MessCharacterCreatorApp. Keep private sample exports local and preserve the existing Xcode user state. **MOCAP CHARACTER SWAP** and **Motion Capture Scene** retain their own destinations and library categories.

## Repository state and decisions

AppFiles already separates Rigged and Animated USDZs on disk. Enumerate both folders in the unified sidebar and use the loaded file to select the destination folder on import. Reuse the existing RealityKit player and transport.

The home screen now derives three destinations from PlayerExample. AppFiles reads the Rigged and Animated folders together and reads loose models once. PlayerViewModel classifies imports from the loaded asset and routes both single-Human formats to USDZ Viewer when opening a file directly.

## Verification

- `xcodebuild -project MessCharacterExampleApp/MessCharacterExampleApp.xcodeproj -scheme MessCharacterExampleApp -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath "$HOME/Library/Caches/MessCharacterCreatorApp/player-266f/Xcode" -disableAutomaticPackageResolution -skipPackageUpdates build` passed using the existing Xcode package checkout directory. The build log is `unified-usdz-viewer-build.log` in the checkout cache.
- A standalone consumer ran the app view model with the built example bundle and an isolated Application Support directory. It verified both types in the sidebar, loose-file observation without duplicate rows, imports into the correct folders, paused opening and playback for the user’s Baked Animation USDZ, and separate MOCAP routing. The result is in `Diagnostics/unified-usdz-viewer.log` in the checkout cache.
- `git diff --check` passed and the changed pages' repository links resolved.

## Remaining issues

The Xcode build and app view-model checks completed this milestone.

## MOCAP SCENE support in USDZ Viewer

The user directed that USDZ Viewer also open MOCAP SCENE exports. Motion Capture Scene remains a dedicated demo. Starting from `451aba4`, include the Scenes folder in USDZ Viewer, keep imports in the viewer that requested them, and open direct file URLs in USDZ Viewer.

Completion requires opening the reported two-slot scene in USDZ Viewer with the scene inspector and transport, selecting it from the sidebar, and confirming the dedicated demo can still present its bundled scene. Use an isolated library for verification.

AppFiles now enumerates all three library categories for USDZ Viewer. The importer keeps the requested viewer, and the app's direct file URL handler explicitly requests USDZ Viewer. The shared scene inspector and transport use the loaded scene metadata.

The user also reported that their imported Human was missing from MOCAP CHARACTER SWAP. The existing copy is in Animated and carries a CoMotion joint map. The swap sidebar now reads Animated alongside Rigged. Imports from both viewers use the folder corresponding to the export's type.

### Follow-up verification

- The arm64 Debug app build passed using the command and cache above. The final build log is `shared-usdz-library-build.log`.
- In an isolated library, the two-slot scene opened and could be reselected in USDZ Viewer. Frame entry, confidence, and part visibility worked there. The dedicated demo opened its four-slot sample, and the view model's direct-open entry point routed to USDZ Viewer. The result is in `Diagnostics/usdz-viewer-scenes.log`.
- The mapped Baked Animation import appeared in MOCAP CHARACTER SWAP and took over at recording frame 570. Switching back preserved playback. A baked file imported from swap appeared in the shared Animated folder. The result is in `Diagnostics/shared-swap-library.log`.
- `git diff --check` passed and the changed documentation links resolved.

## Flattened geometry scopes

An external static USDZ failed when RealityKit omitted an intermediate USD scope before each mesh. The shared importer read 947 authored paths and RealityKit loaded 947 drawables. Repeated mesh names across branches require matching within the surviving parent when the drawable path differs. Keep authored IDs for part visibility, preserve exact matching, and require a unique match in the parent branch.

The milestone is complete when the reported asset imports through USDZ Viewer and repeated names can be toggled independently. Verify with a deterministic regression test and an isolated library. Keep the external export local.

PartMaterials now tries the authored path first. A standalone mesh with a matching entity name can also resolve to the unique authored mesh with that name under its surviving parent. The regression test exercises repeated names in branches with similar prefixes.

- The arm64 Debug app build passed using the command and cache above. The log is `flattened-usdz-scopes-build.log`.
- `xcrun swift test --scratch-path "$HOME/Library/Caches/MessCharacterCreatorApp/player-266f/SwiftPM" --filter 'flattenedGeometryScopePreservesMeshIdentityWithinItsBranch|meshesSharingAMaterialHaveIndependentVisibility'` passed both tests. The log is `flattened-usdz-scopes-tests.log`.
- The built player imported the reported export through the app view model into an isolated library. It exposed 947 authored parts and independently hid and restored the two checked meshes with the same name. The result is in `Diagnostics/flattened-usdz-import.log`.
