# MessCharacterCreatorApp

Render a MessCharacterCreator export in your own Swift app with the `CharacterExportPlayer` package. The native macOS example app, **MessCharacterExampleApp**, uses the same public API for all five examples.

Run the **MessCharacterExampleApp** scheme from the [Xcode project](MessCharacterExampleApp/MessCharacterExampleApp.xcodeproj) on Apple silicon with Xcode 26.3 and macOS 15.8 or later. Choose an example on the home screen, then select a model in the left sidebar or choose **Import USDZ…**. The recording examples open with the included `frames.bin`. In **Live Character Swap**, selecting another Human keeps the recording playing.

| Example | Swift guide |
| --- | --- |
| Rigged USDZ | [Open a Human and toggle its parts](docs/guides/USDZ_VIEWERS.md#rigged-usdz) |
| Baked Animation USDZ | [Play embedded motion](docs/guides/USDZ_VIEWERS.md#baked-animation-usdz) |
| Rigged USDZ with `frames.bin` | [Drive a Human with a recording](docs/guides/RECORDED_MOTION.md#play-a-recording) |
| Swap two Humans on one recording | [Switch characters at the current frame](docs/guides/RECORDED_MOTION.md#swap-characters) |
| MOCAP SCENE USDZ | [Play body slots, inspect detections and synchronize audio](docs/guides/MOCAP_SCENE.md) |

Each viewer supports named part visibility, Shaded and Wireframe, and free camera controls. Recordings and exports with an embedded camera also offer **Source Camera**. Use **Open Recording…** to supply a different recording.

[Published export specifications](docs/guides/EXPORT_FORMATS.md) · [Player plan and sample inventory](docs/internal/todos/USDZ_PLAYER_EXAMPLES_PLAN.md) · [Internal documentation](docs/internal/INTERNAL_DOCUMENTATION.md)

## Model library

On first use, AppFiles seeds five USDZs into the app’s Application Support directory under `MessCharacterExampleApp/Assets/Models` and installs `Recordings/frames.bin` beside the Models folder. **Show Models Folder** opens the writable library in Finder. Drop models into **Rigged**, **Animated**, or **Scenes** for the corresponding examples. Loose USDZs at the top level appear in every section. The sidebar watches directory changes. Imports keep a local copy and give duplicate filenames a numeric suffix. A seed receipt preserves edits and deletions on later launches.
