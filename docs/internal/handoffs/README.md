# Task handoff and recovery

For substantial, multi-stage, or interruption-prone work, or when a handoff is requested, create or update `docs/internal/handoffs/<task-slug>.md` before implementation. Start with the [template](TEMPLATE.md). Routine bounded edits use normal verification.

1. Record the objective, authorization, existing work, and any user-directed stop boundary. Select one milestone with observable completion criteria.
2. Update the handoff after a coherent stage or verification, before an expensive build, before advancing milestones, and before stopping. Record exact commands, outcomes, useful artifact paths, and the next action.
3. On recovery, read the handoff, scoped status and diff, and recent commits. Use the current code to check historical notes. Consult prior conversation only for a missing decision, constraint, or authorization.
4. Continue through authorized milestones and preserve unrelated work. Link active handoffs from the [internal index](../INTERNAL_DOCUMENTATION.md).

[Creator’s recovery workflow](https://github.com/jvcleave/MessCharacterCreator/blob/904a924f0973c2cba670c87d3ac219ca6b448686/docs/internal/handoffs/README.md)
