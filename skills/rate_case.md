# Hand off a rate case

Use `rate_checkpoint` to read and write the shared case. Squadron accepts and records
results; Devin supplies the underlying reports.

## Coordinate work

The task commander assigns executable work through `call_agent` to the task's configured
Squadron agent. That agent uses its tools and skills to coordinate Devin sessions, publish
permitted updates, and ask the operator. A tool absent from the commander's own tool list
is not evidence that the assigned agent cannot use it; require the agent's attempted action
and returned error or specific missing-tool details before recording a capability blocker.

Use `call_agent` with a new task for further executable work, supplying the accepted findings,
remaining actions, and existing Devin owner IDs. Use `response` only to answer an agent's
ASK_COMMANDER question. `ask_agent` retrieves details from completed work without executing
new tools, so it cannot deliver corrections, publish updates, or open a human wait.

Keep the current task open through corrections and reassessment. When a human answer is
required, apply `blocked_run` and continue after the answer. A saved checkpoint or a verdict
with no downstream route does not establish completion; use the task's completion criteria
and `blocked_run`'s unresolved-ask exit conditions.

## Enter work

1. Read the current case before briefing a session, so it receives the latest accepted work.
2. Recover missing context from supplied inputs and recorded reports. Preserve established
   findings when an older launch payload contains different values.

## Hand off work

1. Save accepted results and their source references before returning or routing.
2. Preserve complete per-issue findings so scope, authority, and effective dates survive
   the handoff. Keep raw evidence with its source.
3. Store the continuation supplied by the caller or router so interrupted work can resume.
   Route selection, destination inputs, and stage prerequisites belong to the missions.

Field mappings and write rules belong to `rate_checkpoint`. Slack presentation belongs
to `case_slack`; the mission selects when each update occurs. Supply `squadron-rates`
as the initial channel in communication assignments when no case conversation exists;
reuse the existing conversation otherwise. This fallback does not authorize an extra post.
See the [Slack example flow](../docs/slack-rate-workflow.md#example-root-changes-and-thread-replies).

## Finish

Close the case when the calling task establishes its completion criteria. Retain the
checkpoint for reference or reuse. Read closed cases as history until work is explicitly reopened.
