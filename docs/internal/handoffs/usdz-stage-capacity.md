# Handoff for large MOCAP SCENE imports

Updated November 29, 2026 (America/New_York) from app revision `955e43d`.

## Objective and definition of done

Open the reported tracked-group USDZ in USDZ Viewer and seek on its capture clock with its body slots, confidence, Source Camera, and packaged audio available.

## Current bounded milestone

Fix the app’s stage reads and admit the export’s tracked slots while preserving version 1 and 2 compatibility and the 48-body display limit.

## Scope and authorization

The app owns playback, the import flow, and the package pin. Use the user’s export only for local verification. The working tree has pre-existing Xcode project and user-data changes, including staged files.

## Repository state and decisions

The archive is 68,215,287 bytes and contains separate scene and Human layers, textures, and audio. The baseline pinned importer revision `1967d8a`. The app now pins `0b5728c`, which omits sampled joint arrays from its private validation layer after baking the starting pose. The app also calls the public layer reader for capture metadata, which includes joint samples.

The new pin cleared native validation. The public stage read returned 648,683,529 bytes when tested with a higher budget. The version 2 scene has 4,320 frames at 23.976 fps and 89 body slots, each with a `uint64 mocap:trackID`. Give only the capture metadata read a 768 MiB budget. Admit additional slots when the scene declares a unique track ID for every slot. The renderer and inspector start with at most 48 bodies displayed.

The next open reached metadata parsing. The producer authors every visible score but omits repeated absence and value blocks inside hidden intervals. Slot 89, for example, has five keys and is present only at frame 4257. Read the authored keys at capture ticks and verify that confidence value blocks agree with held detection state. [OpenUSD attribute interpolation and time-varying blocks](https://openusd.org/release/api/class_usd_attribute.html#details)

## Verification

An external SwiftPM consumer called `CharacterPlayer.open` on the supplied USDZ and reproduced the `stage` failure with the 512 MiB composed-layer limit. The original two-version capture metadata parser test passed with `swift test --scratch-path "$cache/SwiftPM" --filter captureSceneReadsScoresAndValueBlocks`. Set `cache` to `~/Library/Caches/MessCharacterCreatorApp/player-266f` and use Xcode 26.3.

The first app patch passed the eight package tests and the Debug Xcode build. The same source probe then encountered the sparse detection and confidence keys. The external `Metadata` probe inspected the keys and confirmed that every gap in this export follows an absent key in both tracks.

The final `ImportCheck` run used `PlayerViewModel.importModel` with a temporary model library. It mounted 89 slots and 1,157 mesh parts across 4,320 frames, verified the copied archive byte for byte, and checked frame seeking, confidence, part visibility, Source Camera, and packaged audio. The optimized run took 74 seconds. Releasing the source player before opening the library copy reduced peak memory footprint from 7,489,589,248 to 6,429,984,832 bytes. Parthena, Motion Clip Timeline, and the built-in four-body scene also opened through `CharacterPlayer.open`.

The final commands used Xcode 26.3 and the checkout cache above.

- `swift test --scratch-path "$cache/SwiftPM"` passed all nine tests. See `capacity-final-tests.log`.
- `xcodebuild -project MessCharacterExampleApp/MessCharacterExampleApp.xcodeproj -scheme MessCharacterExampleApp -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath "$cache/Xcode" -clonedSourcePackagesDirPath "$cache/Xcode/SourcePackages" CODE_SIGNING_ALLOWED=NO build` passed. See `capacity-final-xcode.log`.
- `swift build --package-path "$cache/CapacityCheck" --scratch-path "$cache/CapacityCheckBuild" --configuration release --product ImportCheck` built the driver. `"$cache/CapacityCheckBuild/arm64-apple-macosx/release/ImportCheck" "$capturePath" "$(pwd)/MessCharacterExampleApp/MessCharacterExampleApp/PlayerExamples.bundle"` passed with the supplied file as `capturePath`. See `capacity-final-import.log` and `capacity-legacy-exports.log` for local runtime results.

## Remaining issues and next exact action

The milestone is complete. The app reads the reported tracked capture, and the local smoke driver can repeat the verification against the original archive.
