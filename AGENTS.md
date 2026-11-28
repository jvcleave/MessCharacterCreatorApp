# MessCharacterCreatorApp agent guidance

These instructions apply throughout the repository. Read any more specific guidance in the affected directory. Current source, tests, and adopted contracts take precedence over historical plans.

## Repository map and scope

- Start with the [internal documentation index](docs/internal/INTERNAL_DOCUMENTATION.md). Keep user and Swift integration guides in `docs/guides/`, adopted design in `docs/internal/architecture/`, open plans in `docs/internal/todos/`, and recovery records in `docs/internal/handoffs/`. Record notable shipped product changes in `VERSION_CHANGE_LOG.md` starting with the first one.
- The supplied macOS project is `MessCharacterExampleApp/MessCharacterExampleApp.xcodeproj`. Its target is `MessCharacterExampleApp`. App sources are in `MessCharacterExampleApp/MessCharacterExampleApp/`. Preserve the supplied project format.
- Creator owns the file formats and their terminology. Use the [export references](docs/guides/EXPORT_FORMATS.md) and the [Creator glossary](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/CREATOR_GLOSSARY.md). Describe a planned feature as planned until its normal entry point works.
- Before editing, inspect scoped Git status and the owning code. State one observable outcome. Use `rg` and `rg --files` to narrow inspection and preserve unrelated working-tree and staged changes.

## Implementation

Follow the [player implementation guidance](docs/internal/architecture/IMPLEMENTATION_GUIDANCE.md) for native SwiftUI, MVVM, engine isolation, scheduling, rendering, and file access. Before materially changing a UI interaction, inspect the closest Creator and MessScene implementations and link the relevant examples in a pre-edit update. Use standard SwiftUI controls in this app. MessAppUI is outside its dependency scope.

Use Swift 6 with nonisolated defaults and explicit MainActor isolation for UI owners when implementing the player. Obtain explicit user permission before adding or restoring tooltip or rollover text. Preserve accessibility labels, values, and VoiceOver-only hints.

## Recovery and verification

For substantial or multi-stage work, or a requested handoff, follow the [handoff workflow](docs/internal/handoffs/README.md) before implementation. Keep one bounded milestone and an observable definition of done. Commit and push within the authorized repository and scope.

Use the narrowest check that exercises the changed behavior through its normal entry point. Use deterministic synthetic inputs for package tests and keep private captures out of Git. Keep build products in a stable, checkout-specific external cache with separate SwiftPM and Xcode directories. For documentation-only changes, verify links and review the diff. Skip application builds for those changes. Report a check as passing only after its command succeeds.
