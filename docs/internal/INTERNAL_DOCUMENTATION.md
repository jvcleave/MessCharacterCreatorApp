# Internal documentation

Start with the [repository README](../../README.md) for the purpose of the app. Current code, tests, [repository guidance](../../AGENTS.md), and adopted export contracts govern implementation.

## Architecture

- [Player implementation guidance](architecture/IMPLEMENTATION_GUIDANCE.md) covers SwiftUI, engine ownership, playback scheduling, and renderer lifetime.
- [Export format references](../guides/EXPORT_FORMATS.md) index the versioned producer specifications published with the Swift examples.

## Active plans

- [Swift USDZ player examples](todos/USDZ_PLAYER_EXAMPLES_PLAN.md) covers the supported exports, shared controls, sample exports, and acceptance checks.

## Handoffs

- [USDZ Viewer Region Colors](handoffs/region-colors.md)
- [Example navigation and AppFiles library](handoffs/example-library.md)
- [Swift USDZ player implementation](handoffs/usdz-player.md)
- [Unified USDZ Viewer](handoffs/unified-usdz-viewer.md)
- [USDZ pose write priority inversion](handoffs/usdz-pose-write-qos.md)
- [OpenUSD stage teardown priority inversion](handoffs/usdz-stage-qos.md)
- [Large MOCAP SCENE imports](handoffs/usdz-stage-capacity.md)
- [MOCAP SCENE playback filters](handoffs/mocap-scene-filters.md)

Use the [recovery workflow](handoffs/README.md) and [handoff template](handoffs/TEMPLATE.md) when starting substantial implementation work.
