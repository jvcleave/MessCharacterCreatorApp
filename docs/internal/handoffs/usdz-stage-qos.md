# Handoff for the OpenUSD stage teardown priority inversion

Updated November 28, 2026 (America/New_York) from app revision `074c42c`.

## Objective and definition of done

Run OpenUSD prepare and flatten calls at Default QoS when a User-initiated Swift task opens a USDZ. Verify the effective thread QoS at both native entry points through the app's import flow, including capture metadata and temporary file cleanup.

## Current bounded milestone

Give the native read calls one asynchronous scheduling boundary in `MessUSDZImportKit`, adopt it in the app, and verify and publish both changes.

## Scope and authorization

The new trace follows the previously approved priority inversion fix. The package owns native scheduling and resources. The app owns capture metadata parsing and the package pin. Use an isolated package checkout and preserve the existing MESS submodule and Xcode user data.

## Repository state and decisions

The app pins `74b75e8`, which scopes the buffered pose write to a one-slot arena. The new warning stack contains `UsdStage::~UsdStage` and `PcpCache::~PcpCache`. Those destructors join Default-QoS worker jobs while the Swift caller has User-initiated QoS. Run the synchronous calls on a Default-QoS dispatch queue and suspend the Swift caller until native teardown finishes. Keep the crate version upgrade as an OpenUSD diagnostic for the temporary layer.

The isolated stage-read branch is under `MESS-LocalBuilds/MessUSDZImportKit/stage-read-qos/checkout`. `USDLayerReader` now owns bundle lookup, native buffers, and asynchronous scheduling for both native reads. Capture metadata uses the wrapper and retains its existing parser and cancellation checks.

## Verification

The user supplied the warning and teardown stack. The package suite, app build, and native entry probes passed.

`swift test --scratch-path ../swiftpm --filter USDZImporterTests` passed all 19 tests. `python3 Scripts/verify-native-artifacts.py` passed. Package revision `1967d8a34b816c86177a0ede1f0a3d9237cc6f4e` is on `origin/main`. The app manifest and both resolver locks pin it.

`swift package resolve --scratch-path "$cache/swiftpm"` and `xcodebuild -project MessCharacterExampleApp/MessCharacterExampleApp.xcodeproj -scheme MessCharacterExampleApp -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath "$cache/xcode" -clonedSourcePackagesDirPath "$cache/xcode/SourcePackages" CODE_SIGNING_ALLOWED=NO build` passed, with `cache` at `MESS-LocalBuilds/MessCharacterCreatorApp/USDZ-Stage-QoS`.

The external smoke driver used `PlayerViewModel.importModel` with Thread Performance Checker loaded. Its native probe recorded four `MUSDPrepare` calls and two `MUSDFlatten` calls across Parthena and Mocap Scene. All six ran at User-initiated QoS on the old build and Default on the updated build. Both samples mounted, and the updated build reported no inversion. Logs are under `smoke/baseline/runtime.log` and `smoke/fixed/runtime.log` in the app cache.

The package's `usdz-inspect` imported a synthetic skinned fixture with a `timecode` value and emitted the same upgrade diagnostic. The archive hash matched before and after import, and the directory containing the logged `pose.usdc` was removed. The log is under `MESS-LocalBuilds/MessUSDZImportKit/stage-read-qos/timecode-probe/import.log`.

## Remaining issues and next exact action

The source file from the reported app warning was unspecified. The app probe compared the effective native QoS on public fixtures, including the capture metadata read.
