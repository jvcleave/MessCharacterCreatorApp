# Creator export format specification

Producer specification from [MessCharacterCreator at `904a924`](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/EXPORT_FORMATS.md).

This reference describes files written by MessCharacterCreator for importers
such as MessScene and Fabric. Use the payload's scene structure, bindings, and
metadata to identify its contents. The [Creator glossary](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/CREATOR_GLOSSARY.md)
defines the names used in the editor.

## Choose an export

| Output | Entry point | What the consumer receives |
| --- | --- | --- |
| [Rigged GLB or USDZ](#rigged-and-baked-models) | Human editor → **Export** with **No Motion**, or Export Session → **Rigged** | One Human in its authored reference pose, with its rig and evaluated appearance. Use a mapped Rigged USDZ for live or recorded CoMotion. |
| [Baked Animation GLB or USDZ](#rigged-and-baked-models) | Human editor with a Motion Capture or saved Motion Clip Session, Export Session → **Baked Animation**, or Motion Clip Editor → **Export USDZ** | One Human with baked joint and root motion. Direct Motion Capture bakes include [Source Camera](#source-camera). |
| [MOCAP SCENE USDZ](#mocap-scene-usdz) | Saved Motion Capture → **Actions** → **Export** → **Export USD Scene** | A shared timeline with an animated Human rig for each displayed body slot, plus presence, confidence, and Source Camera. |
| [CoMotion frames](#comotion-frames) | Saved Motion Capture → **Actions** → **Export** → **Export Frames** | `frames.bin`, a recording of detected bodies to apply to a compatible rigged model. |
| [Full Package](#full-package) | Export Session → **Full Package** | A Finder folder of eligible GLB and USDZ models with the saved Human's enabled accessories and anatomy. A selected Motion Capture adds one Rigged USDZ and `frames.bin` pair. |
| [Shareable Human ZIP](#shareable-human-zip) | Saved Human → **Export** or **Share** | A Rigged `Human.usdz` and the editable Human with its source assets. |
| [Motion Clip](#published-motion-clip) | Motion Clip Session → **Export Motion Clip** | A reusable `.messclip` package with a frozen sequence and verified motion source files. |
| [Snapshot PNG](#snapshot-png) | Snapshots → **Share** | The rendered viewport image as a PNG. |

## Rigged and baked models

Both formats use a right-handed coordinate system with Y up and metres as the
length unit. They preserve visible body triangles, enabled fitted accessories,
and all exported skin influences. The output can contain the Human, the Human
with fitted anatomy, or fitted anatomy alone. Fitted anatomy is a skinned
`Skeleton` mesh on the Human rig in either variant. Obtain individually named
bones from the joint hierarchy.

An authored translucent Skeleton uses linear gray with opacity 71/255.
GLB writes the opacity in `baseColorFactor` with `alphaMode` set to `BLEND`.
USDZ writes it as `inputs:opacity` on the bound `UsdPreviewSurface`.

### MessScene compatibility

Creator writes the CoMotion joint map into its Rigged USDZ. Baked joint samples
and the map can coexist in one USDZ. MessScene validates its live CoMotion
import profile on import. Human Creator uses MessScene's geometry thresholds
as the starting values for editable **Budgets**. The Character summary warns
when the prepared geometry exceeds those values. USDZ publication uses the
encoder's format and geometry validation.

Run `bash Tools/verify-messscene-comotion.sh /path/to/MessSceneApp` from Creator
to export synthetic Rigged and Baked Animation USDZs and exercise the MessScene
Models import. The compatibility fixture checks the CoMotion joint map, visible
skinned geometry, and material bindings for opaque, cutout, and blended surfaces.

### Find parts and bindings

| Item | GLB | Single-Human USDZ |
| --- | --- | --- |
| File and scene | Binary glTF 2.0 with `asset.generator` set to `MessCharacterCreator`. Start with the default `scene` and follow its node indices. Geometry and images are embedded. | Open the USDZ package as a stage. The root layer is `Human.usdc` and the default prim is the `SkelRoot` at `/Human`. Its `displayName` carries the Human name. |
| Body | A node and mesh named `body`, when body triangles are present. | Mesh at `/Human/body`, when body triangles are present. |
| Fitted accessory | The node and mesh `name` carry the accessory ID. This includes fitted hair, clothing, and other enabled accessory surfaces. | A mesh under `/Human/item<N>_<identifier>`. The mesh `displayName` carries the catalog title when present and falls back to the accessory ID for missing or blank titles. The prim name uses an export ordinal and the accessory ID, with underscores for non-ASCII-alphanumeric bytes. |
| Fitted anatomy | A node and mesh named `Skeleton`, when included. | Mesh at `/Human/Skeleton`, when included. |
| Material | Follow `mesh.primitives[].material` to `materials[]`. The material name is the same surface ID as its mesh. | Follow the mesh's `material:binding` to the sibling `<meshPrimName>_Material`. For example, the body binds to `/Human/body_Material`. |
| Rig | All skinned mesh nodes reference `skins[0]`. Read `skin.joints`, `skin.inverseBindMatrices`, and `skin.skeleton`. Joint node names carry the Human's joint names. | Follow `skel:skeleton` to `/Human/Rig`. Read `joints`, `jointNames`, `bindTransforms`, and `restTransforms`. The `joints` tokens encode the hierarchy and `jointNames` carry the original names in the same order. |
| Skin weights | Read every `JOINTS_n` and `WEIGHTS_n` pair on each mesh. Joint indices address slots in `skin.joints`. | Read `primvars:skel:jointIndices` and `primvars:skel:jointWeights`. Respect each vertex primvar's `elementSize` and the mesh's `primvars:skel:geomBindTransform`. |
| Surface credits | `mesh.extras.attribution`, an array of strings. | Mesh `customData.attribution`, an array of strings. |

Use indices, prim paths, or relationship targets for references within a file.
Accessory ordinals can shift with the equipped set. Display labels can repeat.
Scope each selected USD mesh to its owning Human or MOCAP SCENE slot.
[glTF 2.0 specification](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html) ·
[USDZ package specification](https://openusd.org/release/spec_usdz.html)

Older Creator exports use the text roots `Human.usda` and `MocapScene.usda`.
Open the USDZ through a USD stage reader so both encodings resolve the same
prim paths, bindings, and packaged textures.

### USDZ material regions

Single-Human Rigged USDZ exports include material regions automatically when
the visible body uses the pinned Default HM08 topology. The region catalog
assigns each exported body triangle once. A region appears when it contains
visible triangles after body and clothing masks. Left and right are the Human's
own sides.
Discover regions on `/Human/body`. Read the `creator` dictionary in the mesh's
`customData`. Version 1 contains `regionVersion = 1`, `triangleCount`, and
`triangleSHA256`.

Each region is a direct child `GeomSubset` with `familyName = "creatorRegions"`
and `elementType = "face"`. Its `customData.creator.regionID` is the stable
identifier. Its `displayName` is the user-facing label. The Face skin region is
`/Human/body/Face` with ID `skin.face` and label `Face`. Read `indices` as
ascending, unique, zero-based ordinals into the parent mesh's exported
`faceVertexCounts`. Version 1 uses triangular faces and vertex-interpolated
`primvars:st`. Scope region IDs to their owning mesh. The mesh's existing
`material:binding` provides the default appearance.

| Display labels | Stable IDs |
| --- | --- |
| Face, Scalp, Neck, Torso, Pelvis | `skin.face`, `skin.scalp`, `skin.neck`, `skin.torso`, `skin.pelvis` |
| Left Ear, Right Ear | `skin.ear.left`, `skin.ear.right` |
| Left Eye, Right Eye, Mouth Interior | `eye.left`, `eye.right`, `mouth.interior` |
| Left and Right Upper Arm, Forearm, Hand | `skin.upper_arm`, `skin.forearm`, `skin.hand`, with `.left` or `.right` |
| Left and Right Thigh, Lower Leg, Foot | `skin.thigh`, `skin.lower_leg`, `skin.foot`, with `.left` or `.right` |

The original Face membership includes the visible lips. Mouth Interior covers
the rest of the oral UV island. The archive owns region labels and membership.
For example, read `skin.forearm.left` from the Left Forearm subset when
assigning a material to that area.

Verify the ordinal mapping before applying a region. For each triangle corner
in `faceVertexIndices` order, append its original bind-space `points` position
and `primvars:st` as five consecutive IEEE 754 Float32 values in little-endian
order, `x`, `y`, `z`, `s`, `t`. Encode either signed zero as positive zero.
Hash the byte stream with SHA-256 and compare its lowercase hex string with
`triangleSHA256`. Use the USD stage's Y-up metres and the original USD UV
values, before any coordinate conversion or V flip. A reader can preserve the
original face mapping explicitly if its mesh importer reorders triangles.
For absent, unrecognized, or unusable region info, load the mesh and its
original material binding through the normal USDZ path.
[OpenUSD face subsets](https://openusd.org/release/api/class_usd_geom_subset.html)

### Materials and textures

Creator writes the evaluated appearance to the bound material on each surface.
Skin and enabled overlays are composited into the body texture. Geometry is
double-sided. Base color uses a linear RGB factor with optional sRGB albedo.
The exported metallic value is zero and roughness is one.

| Material data | GLB | USDZ |
| --- | --- | --- |
| Base color | `pbrMetallicRoughness.baseColorFactor` and optional `baseColorTexture`. Follow the texture's `source` to an embedded PNG or JPEG `image.bufferView`. | Follow the material's surface output to `Preview` (`UsdPreviewSurface`). Read `inputs:diffuseColor` or its connection to `Texture.outputs:rgb`. The `UsdUVTexture` supplies the relative packaged image and the color factor in `inputs:scale`. |
| UVs | `TEXCOORD_0`, with V flipped into the top-left image convention. | Vertex `primvars:st`, read by the material's `UsdPrimvarReader_float2`. |
| Opaque | The material uses default opaque alpha behavior. | The preview shader uses default opacity. |
| Cutout | `alphaMode: "MASK"` and `alphaCutoff: 0.5`. | `inputs:opacity` connects to `Texture.outputs:a`, with `inputs:opacityThreshold = 0.5`. |
| Sheer or blended opacity | `alphaMode: "BLEND"`. | `inputs:opacity` connects to `Texture.outputs:a`, with the default zero threshold. |

Accessory RGB overrides may carry a white RGB texture with its original alpha
to preserve cutouts or blending. Read the bound material and texture together.
Resolve USD texture paths from the shader connection. The export stores images
under `textures/` and shares those image members across MOCAP SCENE slots.
[UsdPreviewSurface specification](https://openusd.org/release/spec_usdpreviewsurface.html)

### Animation and CoMotion joint map

In GLB, a baked result has one entry in `animations`. Sampler input values
are in seconds. The animation writes linear translation and rotation tracks
for the joints and a translation track on the skeleton parent for root travel.
In USDZ, follow the rig's `skel:animationSource` relationship to
`/Human/Rig/Motion`. Sample the `SkelAnimation` using the stage's time codes
and `timeCodesPerSecond`. Root travel is included in the root joint's
translations. Apply the authored root travel once in either format.

Single-Human Motion Capture bakes follow the highest-confidence detection
strictly above 0.20 at each recorded frame. Opening gaps use the authored
reference pose at the first accepted placement. Later gaps hold the previous
pose and placement. The animation includes one sample per recorded frame.
For Motion Clip Session timelines, use the authored sample times. A timeline
can combine source clips with different rates and includes keys for holds
around cuts. Available motion credits appear in GLB animation
`extras.attribution` and `extras.sourceAttributions`, and in USD
`SkelAnimation` custom data under `motionAttribution` and
`motionSourceAttributions`.

The version 1 CoMotion joint map is on `skins[0].extras.coMotionJointMap` in
GLB and on each USD `Rig` prim in `customData.coMotionJointMap`. It contains
`version = 1` and one signed `sourceIndices` entry per exported joint slot.
Values `0…23` address CoMotion's SMPL joints. `0` is the pelvis and appears
once in a compatible rig. `-1` indicates a joint whose motion comes from the
hierarchy without a direct source rotation. Validate the map version, slot
count, index range, and pelvis binding before applying CoMotion.
[Rigging details](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/CHARACTER_CREATOR_ARCHITECTURE.md#glb-comotion-joint-map)

### Source Camera

The embedded perspective camera is named **Source Camera**. Creator includes
it with MOCAP SCENE and single-Human Motion Capture bakes that carry recording
dimensions. Treat its presence as optional when reading previously exported
files. A mesh-only reader can skip standalone camera nodes and use the rig
and material bindings on the mesh nodes.

| File | Find the camera | Find its source resolution |
| --- | --- | --- |
| Baked GLB | Find the scene-root `Source Camera` node and follow its `camera` index to `cameras[]`. Read the node transform and the camera's `perspective` values. | Camera `extras.comotion.sourceResolution` as `[width, height]`. |
| Baked Human USDZ | Open the `Camera` at `/Human/SourceCamera`, with display name `Source Camera`. | Camera `mocap:sourceResolution` as `int2`. |
| MOCAP SCENE USDZ | Open the `Camera` at `/MocapScene/SourceCamera`. | Camera `mocap:sourceResolution` as `int2`. |

Earlier USDZ exports with a Source Camera use `comotion:sourceResolution`.

The camera stays fixed relative to the stage and looks along negative Z with
Y up. Creator infers a centered focal length of `2 × max(width, height)` in
pixels from the encoded recording dimensions. Match the recorded aspect ratio
to reproduce that projection. GLB writes `aspectRatio = width / height` and
`yfov = 2 × atan(height / (2 × focalLengthPixels))` in radians. USD writes
`focalLength`, `horizontalAperture`, and `verticalAperture` with equivalent
lens ratios. The near and far planes are 0.01 and 1,000,000 metres.

The translation uses the same rebase as the animated rigs. For a first accepted
CoMotion placement `(x, y, z)`, the camera position in the output is
`(-x, y, z)`. Baked root travel is relative to that placement. MOCAP SCENE
uses the first displayed detection as the common origin for all slots.
[glTF camera schema](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html#cameras) ·
[OpenUSD camera schema](https://openusd.org/release/api/class_usd_geom_camera.html)

## MOCAP SCENE USDZ

The package opens `MocapScene.usdc` at default prim `/MocapScene`.
`/MocapScene` is an `Xform` whose `customData.mocapSceneVersion` is `2`.
Each `Mesh_01` through `Mesh_08` is an independent `SkelRoot`, authored up
to the peak number of displayed bodies. Apply the single-Human USD mesh,
material, and rig rules under each slot. For example, slot 4 can have
`/MocapScene/Mesh_04/body`, its bound material `body_Material`, and
`/MocapScene/Mesh_04/Rig/Motion`. A scene exported while previewing fitted
anatomy has a `Skeleton` mesh instead of the dressed surfaces in each slot.

Stage time codes run from `0` to `frameCount - 1` at the recorded frame rate.
The slot number is the detection's rank after the preview confidence cutoff
and body limit. Ties preserve archive order. When rankings change, a slot can
show another person in the next frame.

| Attribute on `Mesh_XX` | Meaning |
| --- | --- |
| `mocap:bodySlot` | One-based integer slot number. |
| `mocap:hasDetection` | Time-sampled Boolean that marks a detection present at that recorded frame. |
| `mocap:confidence` | Time-sampled original Float score in `[0, 1]`. The exporter writes a USD value block for absent frames. |
| `visibility` | Time-sampled `inherited` when present and `invisible` when absent. Root-scale keys also hide missing detections in skeletal playback. |

Version 1 scenes use `comotion:` for the same capture attributes.

To inspect slot 4 at frame 100, read `mocap:hasDetection` on
`/MocapScene/Mesh_04` at USD time code `100`. When true, read
`mocap:confidence` at that same time code. Sample confidence at recorded
integer time codes and use the presence flag to distinguish a missing body
from a low score.
[MOCAP SCENE export contract](MOCAP_SCENE_EXPORT_SPEC.md)

## CoMotion frames

`frames.bin` is the little-endian CoMotion rig motion archive. The header
starts with UInt32 magic `0x434D5343`. Creator writes version 3 and converts
compatible version 2 captures on export. Use the header's source and
generation UUIDs, encoded image dimensions, frame rate, and offset index
to identify and read the recording. Each available frame stores zero to eight
detections, with confidence, 24 source joint rotations, source-root
translation, and a separate camera-space placement per person. Failed frames
retain their time slot. Pair the archive with a model carrying the CoMotion
joint map. The model supplies geometry, bind transforms, materials, and
textures. To reproduce the capture projection, use the recorded dimensions
and the [Source Camera](#source-camera) projection rule.
[CoMotion archive layout and compatibility](RIG_MOTION_ARCHIVE.md)

For Fabric's **Body Mesh Character**, the Full Package CoMotion pair supplies
the archive and its corresponding mapped Rigged USDZ. For live CoMotion in
MessScene, import the mapped Rigged USDZ through **Models → Body Mesh →
Import** and use the MESS motion input.
[CoMotion consumer compatibility](RIG_MOTION_ARCHIVE.md#compatibility)

## Export Session result folders

Individual queued results are published under
`EXPORTS/<job-id>/<format>/<variation-id>/`. The model payload is `model.glb`
or `model.usdz`. Anatomy-only results use `skeleton.glb` or `skeleton.usdz`.
Read version 1 `export.json` for `payloadFilename`, `thumbnailFilename`,
session, job, run, row and variation UUIDs, `human` and its saved revision,
and `includesBakedSkeleton`. The `format` values for current models are
`glb` and `usdz`. The `mode` values are `static` for Rigged and
`bakedAnimation` for Baked Animation.

Animated entries include an `animation` object with `sourceKind`
(`motionCapture`, `motionClip`, or `motionClipTimeline`), source ID and
revision, `frameRate`, `durationSeconds`, and `thumbnailTimeSeconds`.
The sidecar `timeline.json` accompanies results with a sequence snapshot.
It records ordered source entries, inclusive one-based trim ranges, placement
and facing settings, and source timing and revisions. The thumbnail
`thumbnail.png` shows the reference pose or a frame of the bake.
Previous-editor runs record their outputs in `Runs/<run-id>/run.json` under
the saved Export Session.
[Export Session storage contract](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/CHARACTER_CREATOR_ARCHITECTURE.md#export-session-storage)

### Full Package

Full Package publishes one numbered folder directly under `EXPORTS/`.
It writes one Rigged model under each of `GLB/` and `USDZ/` and adds one Baked
Animation model per format when motion is selected. Each model uses the saved
Human's body visibility and enabled clothing, accessories, and anatomy when
the run starts. This applies when rerunning earlier Full Package jobs.

When the job selects a Motion Capture, `CoMotion/Human/` contains a copy of
the Rigged USDZ beside `frames.bin`. The archive comes from the same capture
revision as the baked models. The pair can travel as its own folder.

For programmatic discovery read `.creator/package.json` (`version: 1`).
It holds the Human revision, optional motion source and kind, session, job and
run IDs, and `items[]`. Each item contains `id`, `member.format`,
`member.subject`, and `member.mode`, plus animation metadata for baked items.
Current runs write `member.subject` as `Human`. Previously published packages
can also contain `Human + Skeleton` and `Skeleton Only` subjects.
`member.mode` is `Rigged`, `Baked Animation`, or `CoMotion`. Item
thumbnails live at `.creator/<item-id>.png`. A saved timeline record, when
present, is at `.creator/timeline.json`.

The model filename is `<safe Human name> - <mode>.<format>`.
The filename uses `Rigged` for CoMotion pair items. Creator forms the safe
name from `human.name` by replacing control characters, `/`, and `:` with
hyphens, trimming whitespace and periods at the ends, and limiting it to
88 UTF-8 bytes at a character boundary. An empty result becomes `Untitled`.
[Historical anatomy variant filenames and layout](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/todos/FULL_PACKAGE_EXPORT_PLAN.md#folder-layout)

## Shareable Human ZIP

The expanded share folder holds `manifest.json` with format
`messcharacter-share` and `schemaVersion: 2`. Open `Human.usdz` for a
portable Rigged model. The UUID of the saved Human is available in
`/Human` custom data under `creatorHumanID` in this share's model.
Import the `<UUID>.messcharacter/` package with its accompanying `assets/`
and manifest to recover the editable Human in Creator. The manifest inventories
files and digests. The bundled authoring pack remains a pinned dependency.
[Shareable Human ZIP format](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/SHAREABLE_HUMAN_FORMAT.md#usdz-share-version-2)

## Published Motion Clip

The current `.messclip` package has a version 3 `project.json` with a
reference to the hashed `Timeline-<UUID>.json` record. The timeline captures
the frozen order, inclusive source frame ranges, placement and facing
settings, source frame intervals, revisions, and available attribution.
Read its `sources` and the verified payloads named `<sha256>.bvh`,
`<sha256>.mocap`, or `<sha256>.bin`. Creator retargets the sequence to the
selected Human when baking a model. Earlier version 1 BVH packages use `source.bvh`.
[Motion Clip publication](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/handoffs/session-motion-clip-creation.md)

## Snapshot PNG

Snapshots are shared as the existing `Snapshot-<UUID>.png` image file. The
image records the rendered viewport, including the panel arrangement when
captured in 4-Up. Use the model and MOCAP SCENE formats for reusable rigs,
materials, and cameras.

## Native project payloads and historical exports

| Format | Where to find it |
| --- | --- |
| CHAR v1 `Body.bin` and `skeleton/Skeleton.bin` | Native geometry and rig in the saved `.messcharacter` package and Shareable Human ZIP. The Swift library also returns CHAR v1 body data. Positions and matrices use Blender bind space. [Native geometry and rig](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/guides/ASSETS.md#geometry-and-rig) |
| TCHR v1 `TexturedBody.bin` | Optional saved Human payload with CHAR v1 body, top-left UVs, evaluated PNG albedo, linear base color, and credits. [Shareable Human package contents](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/SHAREABLE_HUMAN_FORMAT.md#usdz-share-version-2) |
| TCHR v2 `DressedBody.bin` | Retained historical **BODY MESH** and **PACKAGE** outputs. It carries body and fitted surfaces with a shared calibrated rig and materials. Historical packages can also carry a saved Human, a version 1 share manifest, and optional `frames.bin`. [Dressed BODY MESH format](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/DRESSED_BODY_MESH_FORMAT.md) · [Historical share manifest](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/SHAREABLE_HUMAN_FORMAT.md#historical-dressed-body-share-version-1) |
| `.messcapture`, `.messclipsession`, and `.messexport` | Creator authoring projects. Use the saved capture's exported `frames.bin` or MOCAP SCENE for consumption, a published `.messclip` for a frozen motion sequence, and the exported model files for a completed Export Session. [Saved project packages](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/README.md#saved-project-packages) |
