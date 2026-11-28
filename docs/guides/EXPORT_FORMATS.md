# Creator export format references

Use these producer specifications to find what a Swift app can read from an export. The player plan follows MessCharacterCreator revision `904a924`.

| Input | Where to look |
| --- | --- |
| Rigged or Baked Animation USDZ | Mesh paths, display names, material and skeleton bindings, animation samples, and optional camera. [Creator export format specification](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/EXPORT_FORMATS.md) |
| Mapped Rigged USDZ with `frames.bin` | The USDZ supplies geometry, materials, bind pose, and a CoMotion joint map. The recording supplies frame timing, joint rotations, and camera-space placements. [Joint mapping](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/EXPORT_FORMATS.md#animation-and-comotion-joint-map) and [recorded motion layout](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/architecture/RIG_MOTION_ARCHIVE.md) |
| MOCAP SCENE USDZ | The stage contains the baked body slots, per-frame presence and confidence, a Source Camera, and optional source audio. [MOCAP SCENE export specification](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/todos/MOCAP_SCENE_EXPORT_SPEC.md) |

The [player examples plan](../internal/todos/USDZ_PLAYER_EXAMPLES_PLAN.md) maps these contracts to the proposed Swift examples.
