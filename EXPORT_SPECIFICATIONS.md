# MessCharacterCreator export formats

**MessCharacterCreator 1.0 RC (`6997671`)**

This specification describes the files Creator delivers for models, motion,
and published packages. It defines the Creator-specific fields, coordinate
systems, timing, and relationships between files. Creator versions its custom
formats independently. The CoMotion body archive stores its version as a
little-endian UInt32 at byte offset 4. This release writes version 3.
[1.0 RC release](https://github.com/jvcleave/MessCharacterCreatorApp/releases/tag/1.0-RC)

## File identification

| Output | How to identify it | Contents |
| --- | --- | --- |
| [Single-Human USDZ](#rigged-and-baked-models) | USDZ stage with default prim `/Human`. | Rig, skinned meshes, materials, textures, and optional baked animation. |
| [GLB](#rigged-and-baked-models) | Binary glTF 2.0 with `asset.generator = "MessCharacterCreator"`. | Rigged model with embedded assets and optional baked animation. |
| [MOCAP SCENE USDZ](#source-camera-and-mocap-scene) | USDZ stage with default prim `/MocapScene` and `customData.mocapSceneVersion = 2`. | Baked body slots on a shared timeline, with Source Camera and optional source audio. |
| [CoMotion body archive](#comotion-body-archive) | Binary file, often named `frames.bin`, with little-endian magic `0x434D5343` and version `3`. | Frame timing, body poses, confidence, and capture-space placement. Can drive a separate model with a CoMotion joint map. |
| [Motion Clip Session BVH](#motion-clip-session-bvh) | Text file with `HIERARCHY` and `MOTION` sections. | One skeleton and its evaluated body motion. |
| [Full Package](#full-package) | Folder with `.creator/package.json`, version `1`. | Rigged USDZ and GLB, eligible baked models, and a CoMotion pair for Motion Capture jobs. |
| [Published Motion Clip](#published-motion-clip) | `.messclip` directory with `project.json`, schema version `3`. | Frozen sequence and its verified source payloads. |

## Rigged and baked models

Both containers use right-handed Y-up coordinates in meters. They preserve
the visible meshes, enabled fitted accessories and anatomy, evaluated
materials, and all exported skin influences. The set of meshes depends on
what was enabled at export.

| Data | USDZ | GLB |
| --- | --- | --- |
| Container and root | Open the package as an OpenUSD stage. For one Human, the root layer is `Human.usdc` and the default prim is the `SkelRoot` at `/Human`. Older exports can use a text `Human.usda` layer. | Binary glTF 2.0 with `asset.generator` set to `MessCharacterCreator`. Start with the default `scene` and follow its node indices. |
| Named surfaces | Look for `/Human/body`, `/Human/Skeleton`, and the optional `/Human/Nerves` group. Fitted accessories appear as `/Human/item<N>_<identifier>`. Their `displayName` is the catalog title or accessory ID. Accessory ordinals depend on the equipped set. | The body, fitted skeleton, and nerves use `body`, `Skeleton`, and `Nerves` as node and mesh names when present. Accessory node and mesh names carry the accessory ID. |
| Skeleton | Follow `skel:skeleton` to `/Human/Rig`. Read `joints` for the ordered joint paths, `jointNames` for the original names, `bindTransforms` for the bind pose, and `restTransforms` for the joint-local reference pose. | Read the skinned node's `skin`, then `skin.joints`, `skin.inverseBindMatrices`, and `skin.skeleton`. The joint nodes carry the original names and local reference transforms. |
| Skin weights | Read `primvars:skel:jointIndices` and `primvars:skel:jointWeights` with their authored `elementSize`. Respect `primvars:skel:geomBindTransform`. | Read every `JOINTS_n` and `WEIGHTS_n` pair. Joint indices address entries in `skin.joints`. |
| Materials and textures | Follow `material:binding` and the `UsdPreviewSurface` and `UsdUVTexture` connections. Use the authored `primvars:st` and resolve texture paths inside the package. | Follow each primitive's material and embedded image references. Base color and alpha use the standard glTF material fields, with `TEXCOORD_0`. |
| Credits | Surface `customData.attribution`, when present. | Mesh `extras.attribution`, when present. |

Read the default material binding on each surface. In GLB, use `alphaMode`
and `alphaCutoff`. In USDZ, follow shader opacity inputs and read
`inputs:opacityThreshold` for cutouts.
[OpenUSD package specification](https://openusd.org/release/spec_usdz.html) ·
[UsdPreviewSurface](https://openusd.org/release/spec_usdpreviewsurface.html) ·
[glTF 2.0 specification](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html)

### CoMotion joint map

Rigged and baked models carry a v1 map for driving the rig from CoMotion.
Read `customData.coMotionJointMap` on the USD `Rig` prim, or
`skins[0].extras.coMotionJointMap` in GLB.

| Field | Interpretation |
| --- | --- |
| `version` | Integer `1`. |
| `sourceIndices` | One signed integer per joint in the model's ordered skeleton. Values `0` through `23` address the CoMotion joint slots in the archive. Slot `0` is the pelvis and occurs once in a compatible map. A value of `-1` uses the joint's reference transform inherited through its posed parent. |

Validate the map version, array length, index range, and pelvis binding.
Use the authored joint order with the map. A single-Human USDZ stores one
mapped skeleton at `/Human/Rig`. Each exported skinned surface refers to
that skeleton.

### USDZ material regions

A single-Human rigged USDZ with the visible Default HM08 body can carry v1
material regions on `/Human/body`. Regions cover surviving triangles after
body and clothing masks. Read `regionVersion`, `triangleCount`, and
`triangleSHA256` from the mesh's `customData.creator`.

Each region is a direct child `GeomSubset` with `familyName = "creatorRegions"`
and `elementType = "face"`. The subset's `customData.creator.regionID` is the
stable key. `displayName` is the label. For example, the Face subset has ID
`skin.face` and the Left Forearm subset has ID `skin.forearm.left`. Read
`indices` as zero-based triangle ordinals in the owning mesh's
`faceVertexCounts`. Enumerate the subsets to discover available regions on
each model.

To verify those ordinals, traverse the mesh's `faceVertexIndices` in the
original USD order. For each corner, append the indexed bind-space `points`
and vertex-interpolated `primvars:st` as five little-endian Float32 values
`x, y, z, s, t`. Encode either sign of zero as positive zero and compare the
SHA-256 of the bytes with the lowercase `triangleSHA256`. Do this before
converting coordinates or flipping UVs. If an importer reorders triangles,
retain a mapping to the authored ordinals. When usable region metadata is
absent, render the mesh with its authored material binding.
[OpenUSD GeomSubset](https://openusd.org/release/api/class_usd_geom_subset.html)

### Baked animation

In USDZ, follow `skel:animationSource` to the `SkelAnimation`, normally
`/Human/Rig/Motion` for a single Human. Sample it using the stage's time codes
and `timeCodesPerSecond`. Root travel is in the root joint's translations.
In GLB, sample `animations[0]` using its sampler inputs in seconds. Root
travel has its own translation track on the skeleton parent. Apply authored
root travel once.

Use the authored sample times for a baked Motion Clip Session. Source rates
can vary across the sequence. Motion credits appear in GLB animation
`extras.attribution` and `extras.sourceAttributions`, and on the USD
`SkelAnimation` under `motionAttribution` and `motionSourceAttributions`
in `customData`, when available.

## CoMotion body archive

The RC writes compact version 3. It copies an existing v3 take's pose bytes
or converts a compatible v2 archive into a new v3 file. The layout below
describes v3. Integers and IEEE 754 Float32 values are little-endian. UUID
fields contain the raw 16 UUID bytes.

### Header and frame index

| File offset | Type | Contents |
| ---: | --- | --- |
| 0 | 4 × UInt32 | Magic `0x434D5343`, archive version `3`, header size `128`, frame record version `2`. |
| 16 | 2 × UUID | Capture/source UUID and recording generation UUID. |
| 48 | UInt32, UInt32, Float32, UInt32 | Encoded width, height, frame rate, and frame count. |
| 64 | 2 × UInt64 | Resizing mode and frame-rate conversion mode identifiers. |
| 80 | 6 × UInt32 | Person schema `2`, model compatibility `2`, SMPL compatibility `1`, people capacity (`8` or `48`), stored frame count, failed frame count. |
| 104 | 3 × UInt64 | Index offset `128`, first frame offset, reserved zero. |

At the index offset, read one UInt64 absolute file offset per frame. The
first frame starts at `128 + 8 × frameCount`. Each frame begins with a
28-byte record header.

| Record offset | Type | Contents |
| ---: | --- | --- |
| 0 | UInt32 | Zero-based frame ordinal. |
| 4 | UInt64 | Nondecreasing source frame index. |
| 12 | UInt32 | Status `0` for available, `1` for failed. |
| 16 | UInt32 | Person count, bounded by the declared capacity. |
| 20 | UInt64 | Payload size in bytes. |

An available frame contains `personCount × 892` bytes in recorded pose order.
An available frame can contain zero people. A failed frame has zero people
and a four-byte UInt32 failure code (`1` video decode, `2` prediction,
`3` invalid prediction output). Validate the versions, offsets, and payload
sizes before reading variable-length records.

The sample time for frame ordinal `i` is `i / frameRate` seconds. The
playback interval is `frameCount / frameRate` seconds. For stepped playback
at time `t` inside that interval, select `floor(t × frameRate)`. Empty and
failed frames occupy the same interval as populated frames. A repeated
source frame index can represent a held pose.

For a layout check, consider a 30 fps archive with one person in its first
frame, zero people in its second, and a failure in its third. The index
starts at byte 128 and contains offsets `152`, `1072`, and `1100`. The file
ends at byte `1132`, exclusive. All three ticks occupy the output clock.

### Person record and placement

| Person offset | Type | Contents |
| ---: | --- | --- |
| 0 | Float32 | Detection confidence in `[0, 1]`. |
| 4 | 216 × Float32 | Twenty-four consecutive 3×3 rotations in camera coordinates, row-major within each matrix. The first matrix is source joint `0`. Preserve source slot order for all 24 matrices. |
| 868 | 3 × Float32 | Translation column of the source root matrix, in `x, y, z` order. |
| 880 | 3 × Float32 | Camera-space translation of this person, in `x, y, z` order. |

The rotations are finite and orthonormal with positive unit determinant.
Translations are in meters. To restore the affine transforms, use the
serialized translation for source joint `0`, zero translation for the
other source slots, and `[0, 0, 0, 1]` as each bottom row.

#### Apply a pose to a mapped rig

Use column vectors for the following transforms. The archive's row-major
order describes how matrix elements are stored on disk.

1. Read the model's [CoMotion joint map](#comotion-joint-map), joint-local
   reference transforms, and inverse bind transforms. In USDZ, invert
   `bindTransforms` to get the inverse bind transforms. Accumulate the
   reference transforms in parent order to get the reference world
   transforms.
2. Traverse the joints in parent order again, composing each posed parent
   transform with the joint-local reference transform. For source indices
   `0` through `23`, set the world rotation to
   `C × sourceRotation × referenceWorldRotation`, where the camera-to-scene
   basis is `C = diag(1, -1, -1)`. Keep the composed joint position. Joints
   with source index `-1` keep the composed transform.
3. Compute the target pelvis position by applying the source root transform
   to the homogeneous point `[0, -0.20, 0, 1]` and converting the resulting
   position with `C`. Shift all posed joints by the difference between
   this target and the posed pelvis. Multiply each shifted joint transform
   by its inverse bind transform to get the skinning matrix.
4. Apply the separate person translation to place the skinned model in the
   capture scene. A stored camera-space position `(x, y, z)` becomes
   `(x, -y, -z)` in scene coordinates.

### Saved-take companions

**Export Mocap Data** delivers the body archive. **USDZ Rigged + Mocap** and
the Full Package CoMotion pair deliver the archive with a rigged USDZ.
Tracking IDs and face samples are stored with the saved take when those
capture options were enabled. A saved Motion Capture session stores takes
in `Takes/<take-id>/` inside its `.messcapture` package. Pair
`tracks.bin` and `face-track.plist` from that directory with the exact
body archive bytes from the same take. Both companion formats identify
their body archive by SHA-256.

#### Track identity in tracks.bin

The little-endian v1 file starts with a 60-byte header.

| File offset | Type | Contents |
| ---: | --- | --- |
| 0 | 2 × UInt32 | Magic `0x52544D43` and version `1`. |
| 8 | UUID | Capture UUID. |
| 24 | 32 bytes | SHA-256 of the exact pose archive, stored as raw digest bytes. |
| 56 | UInt32 | Frame count. |

Starting at byte 60, each frame begins with a UInt8 entry count. Each
nine-byte entry contains a UInt64 persistent track ID and a UInt8
matched-detection flag (`0` or `1`). Entries follow pose order and
the count equals the body frame's person count, including zero for
empty or failed frames. Track IDs are unique within a frame and identify
the same person across frames. Represent IDs as 64-bit integers or decimal
strings. A flag of `1` identifies a pose with a matched detection.

#### Facial weights in face-track.plist

Decode a binary property list with `version = 1`, UUID strings `captureID`
and `generation`, the raw 32-byte `archiveDigest`, the `samples` data block,
and integer counts `trackedFrameCount` and `pairedFrameCount`. Verify the
IDs and digest against the body archive and require five sample bytes per
body frame.

| Record byte | Meaning |
| ---: | --- |
| 0 | Flags. Bits 0–2 mark fresh jaw, left lid, and right lid channels. Bit 3 marks calibrated tracking. Bits 4–7 are zero. |
| 1–3 | Evaluated jaw opening, left blink, and right blink weights. Divide each UInt8 by 255. |
| 4 | One-based matched pose index in this frame. Zero indicates no associated body. |

Resolve the pose index against recorded order before filtering or sorting
bodies. To animate a face, apply the three weights to the model's compatible
jaw and eyelid deformation targets before skinning.

## Source Camera and MOCAP SCENE

Creator includes **Source Camera** with Motion Capture bakes and MOCAP SCENE
exports that carry valid recording dimensions. Search for it by the layout
below. Consumers can use the authored camera when present.

| File | Camera | Recorded dimensions |
| --- | --- | --- |
| Baked Human USDZ | `/Human/SourceCamera` | `mocap:sourceResolution`, an `int2` of width and height. |
| MOCAP SCENE USDZ | `/MocapScene/SourceCamera` | `mocap:sourceResolution`, an `int2`. |
| Baked GLB | Scene-root node named `Source Camera`. Follow its `camera` index. | Camera `extras.comotion.sourceResolution`, an array `[width, height]`. |

The capture projection uses a centered focal length of
`f = 2 × max(width, height)` in pixels. Use aspect ratio `width / height`
and vertical field of view `2 × atan(height / (2 × f))` in radians at the
recorded aspect ratio. USDZ stores equivalent lens ratios through
`focalLength`, `horizontalAperture`, and `verticalAperture`. GLB authors
`perspective.yfov` and `aspectRatio`. Match the recorded aspect ratio
when reproducing capture framing. The camera looks along negative Z with
Y up. The near and far clipping distances are 0.01 and 1,000,000 meters. If
the bake uses camera-space placement `(x, y, z)` as its origin, the authored
camera position is `(-x, y, z)`. Baked bodies use the same origin shift.
Earlier USDZ cameras can have `comotion:sourceResolution`.
[OpenUSD camera schema](https://openusd.org/release/api/class_usd_geom_camera.html)

A MOCAP SCENE stage opens `MocapScene.usdc` at `/MocapScene`. Root
`customData.mocapSceneVersion` is `2` and
`customData.mocapPoseSamplingVersion` is `1` for compact pose sampling.
Time codes run from `0` through `frameCount - 1` at the recorded rate.
Each `Mesh_XX` is its own `SkelRoot` with the same rig and mesh layout as
a single Human, relative to that slot.

| Slot attribute | Interpretation |
| --- | --- |
| `mocap:bodySlot` | One-based slot number. In a detector-only scene, Creator takes up to 48 detections per frame strictly above the selected confidence threshold, highest first, with archive order breaking ties. A slot can change occupants. |
| `mocap:trackID` | UInt64 persistent ID when tracking was used. Each recorded track has a slot. |
| `mocap:hasDetection` | Whether the slot has a pose at this recorded frame. In a tracked scene, this includes predicted poses. |
| `mocap:confidence` | Float score in `[0, 1]` when a pose is present. An absent pose has a USD value block. |
| `visibility` | `inherited` for presence and `invisible` for absence. |

Query presence and confidence at recorded integer time codes. An optional
`/MocapScene/SourceAudio` prim references the embedded
`audio/Source.m4a` and starts playback at time code zero. Older MOCAP
SCENE v1 exports use the `comotion:` namespace for capture attributes.

## Motion Clip Session BVH

Read the `HIERARCHY` and `MOTION` sections as BVH. Creator writes Y-up
offsets and position channels in centimeters, degrees for rotation, and a
uniform `Frame Time` in seconds. Follow channel order from the file. The
writer emits `Zrotation Yrotation Xrotation` after the position channels
where present. The root carries travel. The sample at row `i` is at
`i × Frame Time`. The playback span includes the final frame's interval.

A translated non-root joint with a rest offset gets a zero-offset
`<joint>_Translation` parent with the position channels. The named joint
keeps its original offset and carries the rotation. Additional trailing
underscores make a helper name unique. When binding to an exported rig,
match the original joint names and parent relationships, accounting for
these helper parents. Convert centimeters to meters and account for the
rig's bind axes when applying the rotations. The BVH stores rotation
channels in the scene-aligned rest axes.

## Export packages

### Full Package

Start with `.creator/package.json` inside the selected folder. Its
`version` is `1`. `human` identifies the saved Human and its revision.
`motion` and `motionKind` appear when there is a motion source.
`items[]` lists the delivered models. Each item has a UUID `id` and a
`member` with `format` (`usdz` or `glb`), `subject` (`Human` in the
RC), and `mode` (`Rigged`, `Baked Animation`, or `CoMotion`). A baked
item includes `animation.sourceKind` (`motionCapture`, `motionClip`, or
`motionClipTimeline`), `animation.source`, `animation.frameRate`,
`animation.durationSeconds`, and `animation.thumbnailTimeSeconds`.

Use `human.name` to form the filename stem. Replace control characters,
slashes, and colons with hyphens, trim whitespace and periods from both
ends, then take up to 88 UTF-8 bytes at a character boundary. Use
`Untitled` if the result is empty.

| Member | Relative model path |
| --- | --- |
| `Rigged` | `USDZ/<stem> - Rigged.usdz` or `GLB/<stem> - Rigged.glb` |
| `Baked Animation` | `USDZ/<stem> - Baked Animation.usdz` or `GLB/<stem> - Baked Animation.glb` |
| `CoMotion` | `CoMotion/Human/<stem> - Rigged.usdz` with `frames.bin` in the same folder |

Look for `.creator/<item-id>.png` for an item preview and
`.creator/timeline.json` when the job includes a saved timeline record.

### Published Motion Clip

A published `.messclip` package has `project.json` with
`schemaVersion = 3`. Read `sourceFilename` to locate
`Timeline-<UUID>.json` and verify the timeline bytes against `sha256`.
The timeline record has `schemaVersion = 1`. Its ordered `entries[]`
refer to `sources` by `clipID` and specify inclusive, one-based
`firstFrame` and `lastFrame` ranges. Preserve the source `frameInterval`,
credits, and authored position, facing, and blend settings when reading
the sequence.

The source files live at the package root and use a lowercase SHA-256
digest as their filename stem. The digest is the penultimate slash-separated
component of the original source revision. For a Custom Clip, use the
subclip's `sourceRevision` and apply its range before the entry's trim.
BVH sources use `<digest>.bvh`. Capture sources use `<digest>.bin` for
mapping version 1 or `<digest>.mocap` for mapping version 2. The latter
contains a compact body archive followed by three UInt8 weights per
original source frame, in jaw, left blink, right blink order. Use
`subclip.sourceFrameCount` when reading the original source for a Custom
Clip. Apply the same divide-by-255 decoding as for saved facial weights.
`thumbnail.png` is an optional preview. Choose **Export BVH** or a baked
model to receive the sequence already evaluated for a Human.
