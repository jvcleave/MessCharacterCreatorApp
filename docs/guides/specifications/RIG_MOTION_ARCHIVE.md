# Recorded CoMotion for rigged Humans

Producer specification from [MessCharacterCreator at `904a924`](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/RIG_MOTION_ARCHIVE.md).

Creator saves and exports `frames.bin` version 3. The model is a separate
rigged USDZ with the v1 CoMotion joint map. A capture can drive several
compatible Humans, and a single Human can be reused across captures.
MESS and Creator write the same v3 bytes using CMData from CMCaptureKit. CMCapture supplies the validated rig poses to both producers.
Fabric’s **Body Mesh Character** reads the motion file. Embedded MessScene
receives the selected frame directly from the MESS **BODY MESH** channel.
MESS can advance a prepared Mesh Source independently or synchronize its
source frame index to the playing video.

Tracked captures store refined poses in `frames.bin`. The separate `tracks.bin`
companion binds IDs and detection-match flags to the capture UUID and SHA-256
of the exact v3 pose payload. Its entries use the same frame ordinals and pose
order. [CMCaptureKit tracking contract](https://github.com/jvcleave/CMCaptureKit/blob/05a3d740602fd695632dca82b07513bc35bf93fc/TRACKING.md)

**Save New** writes a recorded copy with its own capture and generation UUIDs.
The copied archive preserves frame order, timings, and poses. Creator
rebinds any track and face companions to the copied bytes.

## Person record

Each person record occupies 892 bytes. Each scalar is an IEEE 754 little-endian
Float32. Values appear in this order.

| Byte offset | Values | Meaning |
| ---: | ---: | --- |
| 0 | 1 | Finite detection confidence between 0 and 1 inclusive. |
| 4 | 216 | The upper-left 3×3 of each of the 24 CoMotion skinning matrices, in source joint order, stored row by row in camera coordinates. |
| 868 | 3 | Translation column of the source root matrix, in x, y, z order. The retargeter uses this when registering the Human pelvis. |
| 880 | 3 | Camera-space translation of this person, in x, y, z order. Applied separately to position the entire Human. |

The rig supplies bind transforms, skeletal proportions, skin weights, surface
geometry and materials. V3 omits the ten SMPL shape coefficients, 207 pose
correctives, non-root matrix translations and affine bottom rows from v2.
Rig consumers restore an affine matrix per joint for their existing
retargeters. Rotations must be finite and orthonormal with positive unit
determinant (absolute tolerance 0.01). Converting v2 also validates the
affine bottom row against `[0, 0, 0, 1]` with tolerance 0.001.

## Header and frame index

V3 retains the little-endian v2 header and frame envelope. Byte offsets in
the header are relative to the beginning of the file.

| Bytes | Fields in order |
| --- | --- |
| 0–15 | Four UInt32 values. Magic `0x434D5343`, format version 3, header size 128, frame record version 2. |
| 16–47 | Source video UUID and generation UUID, 16 raw UUID bytes each. |
| 48–63 | UInt32 width, UInt32 height, Float32 native frame rate, UInt32 frame count. |
| 64–79 | UInt64 resizing-mode and frame-rate-conversion identifiers. |
| 80–103 | Six UInt32 values. Person schema 2, model compatibility 2, SMPL compatibility 1, maximum people 8, stored frame count, failed frame count. |
| 104–127 | Three UInt64 values. Index offset 128, first frame offset, reserved zero. |

The index has one UInt64 absolute byte offset per frame. Each record starts
with a UInt32 zero-based ordinal, UInt64 source frame index, UInt32 status,
UInt32 person count and UInt64 payload size. Source indices are nondecreasing.
Available frames (status 0) contain zero to eight person records in the
analyzer's returned pose order. Failed frames (status 1) contain zero people
and one UInt32 failure code, 1 for video decode, 2 for prediction or 3 for
invalid prediction output.
Empty and failed frames retain their original time slots. Confidence filtering,
body limits and pose holds during baking are playback choices.

## Compatibility

Creator reads compatible v2 captures and writes v3 for new captures and
exports. Exporting v2 produces a separate file and preserves the source.
Readers reject unknown versions, incompatible layouts and malformed data.
The original v2 archive is required to reproduce the SMPL body with its
per-detection shape and corrective deformation. Fabric retains that route for
older archives through its geometry node.

| Consumer | Motion | Default model |
| --- | --- | --- |
| Creator Motion Capture | Writes v3 and opens v2 and v3 | Neutral Human from the authoring asset pack |
| MESS Mesh Source preview | Opens v2 and v3 and writes v3 for new sources and subclips | Creator’s bundled rigged USDZ, shared with MessScene |
| MessScene embedded in MESS | Live in-memory rig poses from the BODY MESH channel | Creator’s bundled rigged USDZ, replaceable on BODY and GROUP objects |
| Fabric Body Mesh Character | Opens v2 and v3 files | The same bundled USDZ, replaceable in Settings |
| Fabric Body Mesh Provider geometry | Opens v3 as posed USDZ geometry and v2 as recorded SMPL geometry | Creator’s bundled USDZ for v3 |
| CMResearchKit research app | Full v2 captures for fitting and reconstruction | Research body shape from the recording |

The bundled USDZ was exported from an unedited **NEW HUMAN** with **NO MOTION**.
Its SHA-256 digest is `1bb37d6b7aed9923988f9aa984407f3f58e8adbcc3a2e28e071370e5b72ad943`.
When replacing it, update the Scene and Fabric resources from the same export.
