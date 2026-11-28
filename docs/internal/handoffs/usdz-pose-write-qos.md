# Handoff for the USDZ pose write priority inversion

Updated November 28, 2026 (America/New_York) on `main` at `e421ba8`.

## Objective and definition of done

Remove the cross-QoS wait observed when the import thread writes a baked `.usdc` pose. The app must resolve the rebuilt native package and open the bundled rigged and mocap samples through its player entry point.

## Current bounded milestone

Scope oneTBB concurrency to the caller for the pose write, publish the matching package artifacts, and verify the app using that revision.

## Scope and authorization

The user approved the proposed scoped native fix. `MessUSDZImportKit` owns the bridge and native distribution. `MessCharacterCreatorApp` owns the dependency pin. Use an isolated package checkout and leave the MESS submodule checkout in place.

## Repository state and decisions

The app pins `666bb6033db95cca7d2370bc55ca35391851eaed`. The recorded Xcode warning symbolicates to `bakePose` → `SdfLayer::Export` → `_BufferedOutput::_FlushBuffer` → oneTBB wait. A one-slot arena around the pose export allowed the caller to complete the write and produced byte-identical poses for the bundled Mocap Scene and Parthena samples. The app checkout has pre-existing untracked Xcode user data.

The isolated package branch `codex/usdz-pose-write-qos` is under `MESS-LocalBuilds/MessUSDZImportKit/pose-write-qos/checkout`. Its bridge uses a fresh one-slot arena for `GetRootLayer()->Export(geometryPath)` and preserves the existing export checks.

Package commit `74b75e848ab44077e21188f5f61b99c8ee0cefab` is on `origin/main`. The app manifest and both resolver locks pin that revision.

## Verification

The prototype and diagnostic runs are in the external `MESS-LocalBuilds/MessCharacterCreatorApp/USDZ-QoS-investigation` cache. The prototype covered the native boundary and recorded zero workers in the pose write arena.

`python3 Scripts/build-native.py --arch arm64 --framework-only` and `python3 Scripts/package-native.py` passed in the isolated cache. Packaging ran `Scripts/verify-native-artifacts.py` successfully. The native diff contains the bridge, the matching `MessUSDNative` binary, and their manifest hashes.

`swift test --scratch-path ../swiftpm --filter USDZImporterTests` passed all 19 tests, including pose baking and cancellation cleanup.

`swift package resolve --scratch-path "$app_cache/swiftpm"` and `xcodebuild -project MessCharacterExampleApp/MessCharacterExampleApp.xcodeproj -scheme MessCharacterExampleApp -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath "$app_cache/xcode" -clonedSourcePackagesDirPath "$app_cache/xcode/SourcePackages" CODE_SIGNING_ALLOWED=NO build` passed. The embedded `MessUSDNative` binary matched the resolved package byte for byte. The build log is at `MESS-LocalBuilds/MessCharacterCreatorApp/USDZ-QoS-implementation/xcode-build.log`, where `app_cache` is the parent directory of the log.

The external smoke driver ran `PlayerViewModel.importModel` with Thread Performance Checker loaded, using an isolated model library. Parthena mounted with five parts and Mocap Scene with sixteen parts across four slots. Neither emitted a priority inversion warning. The log is at `MESS-LocalBuilds/MessCharacterCreatorApp/USDZ-QoS-implementation/smoke/fixed/runtime.log`.

## Remaining issues and next exact action

The bundled samples also opened without the warning on the old build, so the smoke confirms import behavior with the fix. The exact asset involved in the original warning is unknown.
