# MessCharacterCreatorApp

Render a MessCharacterCreator export in your own Swift app with the `CharacterExportPlayer` package. The native macOS example app, **MessCharacterExampleApp**, uses the same public API for all three viewers.

Run the **MessCharacterExampleApp** scheme from the [Xcode project](MessCharacterExampleApp/MessCharacterExampleApp.xcodeproj) on Apple silicon with Xcode 26.3 and macOS 15.8 or later. Choose an example on the home screen, then select a model in the left sidebar or choose **Import USDZ…**. **MOCAP CHARACTER SWAP** opens with the included `frames.bin`. Selecting another Human keeps the recording playing.

| Example | Swift guide |
| --- | --- |
| USDZ Viewer | [Inspect a Rigged USDZ](docs/guides/USDZ_VIEWERS.md#rigged-usdz) or [play Baked Animation](docs/guides/USDZ_VIEWERS.md#baked-animation-usdz) |
| MOCAP CHARACTER SWAP | [Switch characters at the current frame](docs/guides/RECORDED_MOTION.md#swap-characters) |
| MOCAP SCENE USDZ | [Play body slots, inspect detections and synchronize audio](docs/guides/MOCAP_SCENE.md) |

Each viewer supports named part visibility, Shaded and Wireframe, and free camera controls. Recordings and exports with an embedded camera also offer **Source Camera**. Use **Open Recording…** to supply a different recording.

[Published export specifications](docs/guides/EXPORT_FORMATS.md) · [Player plan and sample inventory](docs/internal/todos/USDZ_PLAYER_EXAMPLES_PLAN.md) · [Internal documentation](docs/internal/INTERNAL_DOCUMENTATION.md)

## Model library

On first use, AppFiles seeds five USDZs into the app’s Application Support directory under `MessCharacterExampleApp/Assets/Models` and installs `Recordings/frames.bin` beside the Models folder. **Show Models Folder** opens the writable library in Finder. **USDZ Viewer** lists both **Rigged** and **Animated** models. **MOCAP CHARACTER SWAP** lists **Rigged** models, and **Motion Capture Scene** lists **Scenes**. Loose USDZs at the top level appear in every viewer. The sidebar watches directory changes. Imports keep a local copy and give duplicate filenames a numeric suffix. A seed receipt preserves edits and deletions on later launches.

On the first import error, AppFiles creates `MessCharacterExampleApp/Logs/Import.log` in the app’s Application Support directory. The log records the time, viewer, failing step, source path when available, and error details.
