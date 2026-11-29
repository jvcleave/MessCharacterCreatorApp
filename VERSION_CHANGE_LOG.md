# Version change log

## November 29, 2026

**USDZ Viewer** and **Motion Capture Scene** can open tracked MOCAP SCENE exports with more than 48 body slots across the timeline. **Bodies** controls up to 48 performers at once, and scrubbing respects compact detection and confidence keys.

## November 28, 2026

The macOS player opens rigged and baked Human USDZ exports, lists their named parts, and supports live visibility changes, shaded and wireframe display, camera controls, and animation transport.

Mapped Humans now play `frames.bin` in Source Camera or free camera. Switching Humans during playback preserves the recording time and each Human’s part visibility. MOCAP SCENE exports play all body slots together with live confidence, presence and packaged audio. The [Swift guides and export specifications](README.md) cover all five examples.

The home screen opens five example viewers. AppFiles seeds five models and a recording on first use, and the shared sidebar lists imports and Finder changes.

Free-camera edits now update the viewport immediately while a baked animation is paused or playing with Follow Character off.

Included and imported USDZs now show Quick Look thumbnails beside their names in the model sidebar.

The home screen now offers four examples. **MOCAP CHARACTER SWAP** covers recorded playback and switching Humans.

**USDZ Viewer** combines the Rigged and Baked Animation examples in one sidebar. Baked Animation USDZs open paused with playback controls.

Importing a MOCAP SCENE from **USDZ Viewer** opens the scene in **Motion Capture Scene**.

**USDZ Viewer** now opens MOCAP SCENE exports in its own sidebar and shows their scene controls. **Motion Capture Scene** provides a dedicated demo.

**MOCAP CHARACTER SWAP** lists Rigged and Baked Animation imports from the shared model library.

USDZ Viewer preserves independent part visibility when RealityKit flattens a geometry scope containing meshes with names reused in other branches.

Baked USDZ pose writes now stay on the import thread, avoiding a wait on lower-priority workers.

The model sidebar shows a spinner on the thumbnail of the model being opened or swapped in.

USDZ imports show a preview and spinner under **Imported Models**. **MOCAP CHARACTER SWAP** saves readable imports and explains when a compatible rig is required for recorded playback.

MOCAP SCENE playback offers Confidence and Bodies filters in USDZ Viewer and the Motion Capture Scene demo.

**REGION COLORS** shows every verified material region on a Rigged USDZ together, with solid fills, shared outlines, and a selectable color key.

USDZ imports now run OpenUSD stage reads and teardown at the same priority as the native worker threads.

MOCAP SCENE playback holds each recorded pose until the next capture frame. When two performers exchange body slots, their poses and visibility switch together. Follow Character uses the same recorded pose in single-slot scenes.

**USDZ Viewer** and **Motion Capture Scene** accept up to 20 baked body slots. The **Bodies** slider can be set as high as 20 in multi-body scenes.

Imported model cards now have a trash button that moves the example app’s library copy to the Trash after confirmation.

MOCAP SCENE body slots start collapsed in the inspector. Expand a slot to see its detection status and part controls.

The playback bar includes a **Mute** toggle next to **Loop** for packaged source audio.

**USDZ Viewer** and **Motion Capture Scene** raise the **Bodies** limit to 48 baked body slots.
