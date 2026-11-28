# Example library and navigation

Starting at 9de26bb. The user approved shipping all five USDZ files and frames.bin from ~/Documents/USDZ. Deliver five home screen destinations and a reusable model sidebar. AppFiles owns the bundled catalog and durable imports. Verify the built bundle, model switching, recording continuity and import persistence.

The seeded Models folder supplies every sidebar. First-install receipts preserve deleted seeds. Directory events trigger enumeration for each open window. Verify Finder changes and managed imports using an isolated Application Support root and the final built resource bundle.

Verified the Xcode 26.3 arm64 Debug app build. All six bundled resources match the supplied files by SHA-256. A standalone consumer exercised AppFiles and PlayerViewModel against the built bundle and an isolated writable library. It opened all five destinations, observed an external addition and removal, imported a USDZ, switched Humans at frame 570 and reopened the library with imported models and deliberate deletions intact. Logs are in the checkout-specific cache under library-build.log and library-check.log.

## Import progress and recording compatibility

Starting at `d111865` on November 28, 2026 EST, show a source preview and spinner under Imported Models until the import completes. The normal model row already supplies both visuals. Use the same row for the pending import and keep source access alive during Quick Look.

The user wants a readable USDZ imported from MOCAP CHARACTER SWAP to remain in the library when the selected viewer cannot use it. Save the file, report the rig requirement in the alert, and keep the current recording and character active. Verify the reported static asset and a mapped asset in an isolated library. Keep the external files local.

The view model publishes the source URL as soon as the import starts and clears it on completion, replacement, or navigation. The sidebar shows the pending source row and hides its managed copy until the operation finishes. The swap compatibility check runs after AppFiles commits the copy.

- `xcodebuild -project MessCharacterExampleApp/MessCharacterExampleApp.xcodeproj -scheme MessCharacterExampleApp -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath "$HOME/Library/Caches/MessCharacterCreatorApp/player-266f/Xcode" -disableAutomaticPackageResolution -skipPackageUpdates build` passed with the existing package checkout directory. The checkout cache contains `import-preview-build.log`.
- A standalone consumer used the prepared app bundle, AppFiles and the app view model in an isolated library. Quick Look generated a preview for the static USDZ. The rig alert left the saved asset, recording, and frame 570 available. The saved copy opened in USDZ Viewer, a mapped import took over at frame 570, a malformed file was rejected, and cancellation cleared the pending preview. The result is in `Diagnostics/import-preview.log`.
- `git diff --check` passed and the changed guide links resolved.
