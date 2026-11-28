# MOCAP SCENE USDZ export spec

Producer specification from [MessCharacterCreator at `904a924`](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/todos/MOCAP_SCENE_EXPORT_SPEC.md).

**Status** · Implemented in Creator

**MOCAP SCENE** bakes the animated Humans visible in the Motion Capture mesh
preview into one USDZ scene. Each displayed body has its own rig animation,
placement, visibility, and CoMotion confidence samples on a shared timeline.

## Motion Capture workflow

Choose a saved Motion Capture and select **Default Human** or a saved Human.
For detector-only playback, adjust **BODIES** and **CONFIDENCE** in the mesh
preview. A tracked capture already selects one performer. Open **EXPORT**
under **ACTIONS** in the left panel, choose **EXPORT USD SCENE**, and select
a `.usdz` destination.
For example, with **BODIES** set to 2, a frame with two qualifying detections
shows two instances of the selected Human. A frame with one qualifying
detection shows one instance.

The export snapshots the capture revision, prepared Human, displayed surface,
and performer track or detector filter settings when requested. It bakes the
full recording at its recorded frame rate. Each dressed performer carries the saved
Human’s visible body, enabled clothing, Skeleton and Nerves on one rig. **NO BODY**
omits the body mesh. The **SKELETON** inspection view exports its selected fitted anatomy.
The mesh preview supplies the pose and placement rules. Export evaluates every
recorded frame from the snapshot, including frames the preview clock skips
during playback.

Enable **INCLUDE AUDIO** before export to include the saved source
movie’s soundtrack. The option defaults off, requires a source audio track,
and is independent of preview mute.

## Body selection and timing

Use the preview’s selection rule on every frame. For detector-only captures,
keep detections whose confidence is strictly above **CONFIDENCE**. Sort them from highest to lowest
confidence, preserve archive order for ties, and take up to **BODIES**. The
first eligible detection drives `Mesh_01`, the second drives `Mesh_02`, and so
on. Create slots up to the peak number of displayed bodies in the recording,
with a maximum of eight. [CoMotion archive format](RIG_MOTION_ARCHIVE.md)

In a detector-only capture, a slot identifies a position in that frame’s confidence ranking. If two people
swap rank, their assignments swap on the next recorded frame. Preview parity
is measured at recorded frame times. At fractional time codes, USD readers may
interpolate the animation between detections. Tracked captures use one slot
for the performer present in the most frames. Each ordinal resolves that
track's pose index, so its slot remains stable through confidence changes.
Predicted poses remain visible while the track is present.

For a capture with `N` frames, use time codes `0` through `N - 1`, with both
`timeCodesPerSecond` and `framesPerSecond` set to the encoded frame rate. Preserve
empty frames, failed frames, and frames without a selected pose. Hide a slot
whenever that frame has no pose for it. Keep its previous pose while hidden,
using its first valid pose at the start. At reappearance, key the new pose and
placement at the recorded time.
Key the rig’s root scale to zero on absent frames so players that skip animated
USD visibility still hide that slot during playback.
[OpenUSD animated values](https://openusd.org/release/user_guides/time_and_animated_values.html) · [OpenUSD visibility](https://openusd.org/release/api/class_usd_geom_imageable.html)

## USDZ scene structure

Package one binary USD root layer named `MocapScene.usdc` and the textures it references.
Use `/MocapScene` as the stage’s default prim. Its `customData` contains the
integer `mocapSceneVersion` with value `2`. Version 1 scenes use the `comotion:`
prefix for the capture attributes described below. Each `Mesh_XX` child is a
`SkelRoot` with its own skeleton binding and `SkelAnimation`. Scope animation,
mesh, and material bindings to their owning slot. Reuse identical texture
payloads across slots. [OpenUSD skeletal bindings](https://openusd.org/release/api/_usd_skel__schemas.html) · [USDZ package specification](https://openusd.org/release/spec_usdz.html)

Use meters and a right-handed Y-up stage. Convert each detection to the selected
Human’s local joint poses and convert its camera-space placement to the shared
scene coordinates. Use the first displayed detection in the recording as the
common placement origin for every slot. A common origin preserves the captured
separation and travel between bodies when each rig is animated independently.
[Current capture bake placement](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/Sources/MessCharacterCreatorKit/Export/CharacterMotionClip.swift)

### Source audio

When enabled, the package contains one `audio/Source.m4a` asset shared by the
scene. The `SpatialAudio` prim at `/MocapScene/SourceAudio` references that
asset and uses `nonSpatial` and `onceFromStart` with a start time of zero.
Encode from movie time zero, preserving any leading silence, up to the shorter
of the movie duration and the recorded frame count divided by its frame rate.

### Source camera

Include a perspective `Camera` at `/MocapScene/SourceCamera` and store the
encoded frame width and height as `mocap:sourceResolution`. The camera uses
the centered projection from **SOURCE CAMERA** with a focal length in pixels of
twice the longer image edge. Set the filmback and lens values in USD units so
their ratios preserve both axes of that projection. The camera looks down
stage negative Z and shares the same translation offset applied to the baked
bodies. This preserves the framing at the recording aspect ratio. Select
**Source Camera** in a USD viewer that exposes the scene's cameras.
[OpenUSD camera schema](https://openusd.org/release/api/class_usd_geom_camera.html)

A single-Human **BAKED ANIMATION** export using a Motion Capture writes the
same camera using the placement origin of that bake. USDZ uses
`/Human/SourceCamera` and `mocap:sourceResolution`. Earlier USDZ bakes with a
Source Camera use `comotion:sourceResolution`. GLB uses a separate scene-root
camera node and stores recording dimensions in `extras.comotion.sourceResolution`.

MessScene offers **Create Camera** for a placed USDZ model with an embedded
camera. For the interactive check, place a Creator MOCAP SCENE export, create
the camera, and compare its framing with Creator’s **SOURCE CAMERA** at the
recording aspect ratio. [MessScene implementation](https://github.com/jvcleave/MessSceneApp/commit/90e3f2fd2e2e2a88d2bb0c47acb1045950be88be)

### Confidence and presence

Attach these properties to each `Mesh_XX` prim. A reader can look up the raw
confidence for a slot at the same time code used to inspect its pose.

| Property | Type | Value |
| --- | --- | --- |
| `mocap:bodySlot` | Custom `int` | One-based slot number. |
| `mocap:hasDetection` | Custom `bool`, time-sampled | `true` when a recorded pose drives this slot for the frame, including a tracked prediction. |
| `mocap:confidence` | Custom `float`, time-sampled | The recorded CoMotion score from `0` to `1` when present. A predicted pose carries the last matched confidence. A USD value block (`None`) represents an absent sample. |
| `visibility` | USD `token`, time-sampled | `inherited` when present and `invisible` when absent. |

Read confidence at recorded frame times and use `mocap:hasDetection` to
determine whether a score is available. A viewer can use the score for a
readout or to filter the poses present in the scene. The following
excerpt shows slot 4 with a score of `0.2` at frame 100. This scene used a cutoff
below `0.20` so the detection qualified. [OpenUSD attributes and value blocks](https://openusd.org/release/user_guides/time_and_animated_values.html)

```usda
#usda 1.0
(
    defaultPrim = "MocapScene"
    startTimeCode = 0
    endTimeCode = 102
    timeCodesPerSecond = 30
    framesPerSecond = 30
    metersPerUnit = 1
    upAxis = "Y"
)

def Xform "MocapScene" (
    customData = {
        int mocapSceneVersion = 2
    }
)
{
    def SkelRoot "Mesh_04"
    {
        custom int mocap:bodySlot = 4
        custom bool mocap:hasDetection.timeSamples = {
            100: true,
            101: false,
            102: true,
        }
        custom float mocap:confidence.timeSamples = {
            100: 0.2,
            101: None,
            102: 0.36,
        }
        token visibility.timeSamples = {
            100: "inherited",
            101: "invisible",
            102: "inherited",
        }
    }
}
```

## Export completion

Prepare the scene from immutable inputs on a worker and report progress and
cancellation through the Motion Capture view model. Validate the saved archive
and its revision before baking. Require at least two recorded frames and one
qualifying detection across the recording. If the cutoff excludes every
detection, tell the user to adjust **CONFIDENCE**. If the archive contains zero
detections, report that the capture has no bodies to bake. Report source and
write errors at the export action. Publish the USDZ atomically after all slots,
animations, and assets have been written successfully.

## First proof and acceptance

Start with a two-body capture and a dressed Human. Export one USDZ and compare
recorded frame times with the mesh preview. Confirm that each visible slot has
the expected rig pose and root placement, that relative spacing is preserved,
and that both slots animate when reopened in the intended USDZ viewer.

- Exercise a rank swap between two detections and confirm that slot assignments
  and recorded confidence follow the mesh preview at the sampled frames.
- Check a frame with one displayed body, an empty frame, and a failed frame.
  Reopen the USDZ and read back the hidden slot’s visibility, presence, and
  absent confidence at each of those times.
- Include a four-body sample where slot 4 records `0.2` at frame 100 with a
  lower cutoff. Repeat with a cutoff of `0.20` to check the strict comparison.
- Verify textures, accessories, and fitted anatomy against the selected preview
  surface. Confirm output when the job is cancelled or its source is invalid.

- Compare projections through **Source Camera** with the mesh preview for
  portrait and landscape recordings. Reopen the USDZ and confirm the authored
  camera, its placement, encoded image dimensions, and lens ratios.
