# Communicate rate-case progress

The shared Slack instructions above apply in full. Use this rate guidance alongside
the current task's named communication points; it grants no additional posting permission.

## Recover the message before updating it

1. Use `rate_checkpoint` to read the case, including `slack.root_message_id` and saved root
   text. Carry these into communication assignments and preserve them through handoffs.
2. When an update is permitted, edit the saved message by ID. Resumption, session discovery,
   and a new mission do not justify creating another root. Entry tasks only recover context.
3. Only when the case has no root, create one at the mission's permitted point in
   `squadron-rates`, then immediately save the returned ID and full text in the checkpoint.
   Preserve an uncertain creation as pending and recover its ID before trying another post.

## Choose the update

Routine progress updates the root's Cause, Status, and labeled PR links. The ticket, PR,
and CI already contain the detail, so an opened PR or expected test result needs no reply.

| Event | Root update at its permitted point | Thread message |
| --- | --- | --- |
| New investigation | `:mag: Investigating`; Cause stays "Under investigation" until accepted | None |
| Investigation accepted or WAI assessed | Short accepted Cause; findings on Jira | None |
| Fixing | `:hammer: Fixing` | None |
| Fix PR opened | Add the labeled fix PR link | None |
| A/B cases and audit | `:test_tube: Testing`, then `:microscope: Auditing` | None |
| Bruno tests authored and pre-staging results assessed | `:writing_hand: Authoring Bruno tests`; add the tests PR link | None |
| Lessons recorded | `:memo: Recording lessons`; add any lessons PR links | None |
| Review or staging verification assessed | Keep root current for the next decision | Review pause update, then ask |
| Operator confirms staging deployment | `:test_tube: Verifying in staging` | None; perform verification |
| Human answer needed | `:question: Blocked on question` | Human ask; also a pause update during review |

Use the task's status at each step. These examples do not authorize updates during entry
or discovery beyond the task's explicit permission. An empty PR list has no heading.

Discovery's "session suspended, fix/cases absent, no discrepancies" is internal context:
no post, even when shortened. Audit evidence and routing decisions also stay in the case
record and linked work. A real blocker needs the consequence and requested action, not
an attached coordination report.

## Ask and keep review open

Use `rate_checkpoint` for the `human_wait` record and this skill for communication
when applying `blocked_run` to a screened human dependency. Product questions go to Jira; ask the
operator to follow up when answers are available. Mechanical questions go through the
human-ask tool. Restore the root status when the answer permits work to continue.

During `review_followup`, every iteration that leaves review open ends with:

1. Update the root with the latest accepted Cause, status, and PR links.
2. Post a concise pause-status reply stating the assessed result or blocker and what is
   awaited. Example: "Staging verification passed; awaiting your review or merge confirmation."
3. Immediately call `builtins.human.ask` without `timeout_seconds`, with the next decision
   and choices. The ask blocks, so posting afterward would leave the thread silent while
   waiting. Keep the task open, act on the answer, reassess, and repeat until the mission's
   closure criteria are met. Do not duplicate the ask body in the pause update.

Expected pre-staging failures explain the baseline; they do not verify the deployed fix.
After confirmation of manual staging deployment, assess fresh Bruno results before the
next review ask. Corrections remain in the current review task. Merged PRs finish the
workflow; production checks require an explicit request.

## Wording examples

**Cause:** "Incorrect Washington tax settings exempt sales-tax-holiday items and software
maintenance that should be taxable during the applicable periods."

**Product question:** "The ticket and published guidance disagree on the applicable rate.
Please confirm the intended treatment on <jira-url|the ticket> so the fix can proceed."

**Review ask:** "Ready for review: <fix-pr-url|Fix and cases>, <bruno-pr-url|API tests>,
<lessons-pr-url|Lessons>. A/B checks support the correction; API tests reproduce the issue
before staging deployment. What should I review or change? Please follow up when the fix
is deployed to staging. If applicable, provide any relevant deployment details so I can
verify the fix."

Adapt these to assessed facts and use actual links. Include material limitations needed
for the decision, not test inventories or implementation reports. Later review asks need
only the latest outcome and next decision, not the entire initial summary.

See the [full example flow and review choices](../docs/slack-rate-workflow.md#example-root-changes-and-thread-replies).
