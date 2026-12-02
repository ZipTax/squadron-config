# Communicate progress or updates via Slack

Apply these instructions to every Slack post, root edit, and human ask, including
read-only discovery, verification, tool payloads, and follow-up iterations.
Format and deliver only the communication explicitly permitted by the current mission
step and assignment. These instructions grant no additional posting permission. If the assignment
contains no communication permission, return the work result without publishing;
"report findings" does not authorize a Slack message.

## FORBIDDEN

These restrictions cover the entire payload: text, blocks, attachments, root edits,
thread posts, and every human-ask field.

- **Do not publish internal coordination reports:** session inventories, ownership or
  resumability checks, handoff comparisons, absence checks, routing decisions, or
  "everything lines up" summaries. Shortening these reports does not make them publishable.
- **Do not publish session/checkpoint diagnostics:** session IDs, activity timestamps,
  suspended/archived flags, checkpoint revisions, field dumps, serialized output, trigger
  label checks, or history-provenance bookkeeping.
- **Do not announce routine progress in the thread:** discovery complete, investigation
  starting/finished, PR opened, tests authored, expected test results, stage transitions,
  routine feedback completion, or closure. Update the root's permitted fields instead.
- **Do not paste technical reports into Slack:** SQL/schema details, branch names, commit
  hashes, test-case inventories, or raw logs. Link the relevant work and describe the
  product consequence only at the mission's permitted communication point.
- **Do not announce answers or waits:** acknowledgements, paraphrases of an operator's
  answer, and "awaiting confirmation" or pause-status replies do not require attention.
  Act on the answer without posting a reply.
- **Do not accompany a human ask with a gateway post.** State the action or decision
  needed in the ask itself, with only facts that materially affect that decision; it is
  the single thread notification.

## 1. Apply the assigned communication point

Before each call, match its purpose to the permission in the assignment and check the
actual draft against FORBIDDEN and the format below. If no permission applies, send nothing
and continue the work. Completing an analysis or reaching a verdict does not authorize a post.

For an authorized question, state the decision needed and its consequence, then use
`builtins.human.ask`. The ask supplies the thread message. Follow the workflow's procedure
for saving the question, waiting for an answer, and continuing work.

Thread messages require a specific unresolved human action or decision that is needed now.
Before sending, identify what the person must do, why available evidence or authorized work
cannot resolve it, and whether an earlier answer already permits the next action. If the
answer permits work, perform that work before considering another ask. Waiting for a
session or CI, missing optional details, and reaching another iteration are not human
dependencies. A staging deployment the operator reports as pending or scheduled is a
dependency: keep one ask open for its confirmation. Do not repeat an answered question without new evidence invalidating the
answer; explain that evidence and the remaining action in the ask.
Review follow-up alone does not authorize a notification. A ready-for-review ask is allowed
when completed work needs the operator's review or disposition.
Keep supporting evidence in the linked work; update the root only at its named step.
During review, keep the root current and include the latest assessed result and next
decision in the review ask. Do not turn intermediate results into reports.

Examples of the publication check:
- Discovery returns session ownership and a recommended entry: no thread post.
- An evidence pull completes: no completion announcement.
- An assessment identifies needed corrections: continue work; ask only if a human
  decision is required. A request to "report findings" does not authorize publication.

Check each new draft, including after session replies; checking an earlier message does
not cover the next one.

## 2. Compose the root

The root body contains Title, Cause, Status, then PRs when present. Read the saved root
before editing to preserve current facts and links, then render this format. Remove extra
sections and commentary already present; preserving facts does not mean preserving prose.

- **Title:** link the ticket key to its Jira ticket, followed by the title, so readers can
  open the ticket from the header. Use Slack `<ticket-url|ticket-key>` syntax and the
  ticket's actual browse URL.
- **Cause:** the accepted problem and its effect, with uncertainty where needed. Keep it
  to two sentences and at most 30 words. Do not include the proposed solution or
  implementation details. Use "Under investigation" until an accepted cause is available.
- **Status:** the complete label specified in your task instructions, including its emoji.
- **PRs:** one labeled link per line, using repository and purpose, such as
  `txc-sqlserver-database fix`, `txc-bruno tests`, or `squadron-config lessons`.
  If no PRs exist, omit the entire section, including the `PRs:` heading, so the gateway
  mission links below it do not appear to be PR entries.

Do not add change summaries, branch names, commit hashes, labels, database objects, row counts,
test results, or audit commentary to the root. Do not annotate PR links with those details.
The gateway appends the mission links and requester footer; do not recreate it in the body.

Use Slack mrkdwn with line breaks, `*bold*` titles, and `<url|label>` links:

```text
*<https://taxcloud.atlassian.net/browse/DEV-10679|DEV-10679>: NEW TIC - Carbon Credits - TIC 99985*
Cause: Carbon credits are missing from the tax catalog, so purchases default to taxable even in jurisdictions where they should be exempt.
Status: :writing_hand: Authoring Bruno tests
PRs:
- <fix-pr-url|txc-sqlserver-database fix>
- <bruno-pr-url|txc-bruno tests>
```

## 3. Write product-level summaries and permitted thread messages

State the affected behavior and consequence in product language. A reader should understand
it without knowing the database schema, repository layout, or orchestration. Translate the
meaning rather than compressing a technical report into one long sentence.

For the root Cause, replace "20 StatesTaxMatrix rows have PercentTaxable=NULL, interpreted
as 0%" with "Incorrect Washington tax settings exempt sales-tax-holiday items and software
maintenance that should be taxable during the applicable periods."
Keep database objects, column values, internal pipelines, row counts, and TIC inventories
in the linked findings. Include a date or identifier only when essential to understanding
an outcome or answering a question.

Write questions and blockers as concisely as possible without losing context, consequence,
or meaning. For example: "The ticket and published guidance disagree on the applicable
rate. Please confirm the intended treatment on <jira-url|the ticket> so the fix can proceed."
Apply the same guidance to every visible human-ask field, including `additional_context`;
omit it when the question is self-contained. Do not paste internal reports or checkpoints.

Review asks lead with the action or decision needed. Include only facts that change what
the operator should do or must know to decide; omit routine successful checks, completed
stages, and inventories of findings. The initial review ask may include a ready-for-review
heading and labeled PR list so the operator can open the work. Keep supporting detail
in the linked work.
Use the workflow's review instructions for the required follow-up.
Adapt this to assessed facts; a PR proposes a correction, while test results provide evidence.
Use clickable `<actual-url|label>` links from the case record or tool results so readers can
open the detailed findings and evidence without reproducing them in Slack.

After a question is answered, update the root status. A routine resolution or expected
verification result needs no separate reply.

## 4. Deliver and record the update

Use the configured case-memory instructions to read and save the case.

1. Read the current case before writing, including `slack.root_message_id` and the saved
   root text, so the update preserves newer findings and links. A saved root ID selects
   `gateway.edit`, including after restart; do not post a replacement root.
   Check the draft against the assigned permission and root/reply rules above. Rewrite
   technical findings for the reader; omit internal coordination reports entirely.
2. **Create a root only at an authorized communication point when none exists:** read the
   ticket title and save the desired text with `root_post_pending: true`. Post with
   `root: true` and the initial channel supplied by the mission or assignment before a
   human ask can select the default channel. Reuse the saved root and existing mission
   conversation when present; this fallback channel does not authorize replacing an existing
   conversation or an entry-task post. Save the returned ID
   immediately in `slack.root_message_id`, together with the full text and runtime's mission
   thread ID; clear `root_post_pending`. Later updates reuse this root.
3. **Edit the root:** render the root fields above using the latest case facts, omitting PRs when empty. Persist `root_text` with
   `update_pending: true`, then call `gateway.edit` with `id: slack.root_message_id` and complete text.
   On success, save `published_text` and clear `update_pending`.
4. **Post a permitted reply:** routing comes from the mission thread; omit payload routing
   keys. Record the last confirmed update in `last_update` so resumption skips delivered replies.

Slack delivery is nonblocking. On failure, record the failure and pending update in the case
record and mission result, then continue mission work. Mark delivery only on success.
Retry a failed edit against the same ID using the latest desired text on the next update.

If an uncertain root post leaves `root_post_pending` set with no root ID, flag the missing
reference for operator recovery and continue mission work. Recover that reference before
posting another root so the case keeps one conversation.
