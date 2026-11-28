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
