# Author and review API regressions

Use [Author Bruno tests](https://github.com/FedTax/txc-bruno/blob/main/.agents/skills/author-bruno-tests/SKILL.md)
to author the tests and open or update the Bruno PR with the accepted filters.
Link it from the fix PR while preserving its current description. Use
[Review a Bruno run](https://github.com/FedTax/txc-bruno/blob/main/.agents/skills/review-bruno-ci/SKILL.md)
to assess automatic staging CI against the supplied deployment state and the
should-change and guardrail expectations. This assignment includes authoring and review;
the authoring step does not independently execute API requests.
Add observed CI results to the Bruno PR after review. Keep session history in the
ticket registration, not the PR body.

Continue on the existing Bruno branch/PR; otherwise create a ticket branch. Own only
the Bruno repository, not the SQL fix branch. Updating the SQL PR's link does not
authorize changing its implementation or cases.

Author and review V3 regressions in `FedTax/txc-bruno` from the ticket, fix PR, and accepted audit findings.
The API suite locks in an independently established expectation; copying the variant arm's
output would only preserve whatever the implementation currently does.

Read `txc-bruno` repository instructions, its README, and a comparable per-ticket regression
folder. Register using the SQL repository's `registering-on-the-ticket` skill with
tag `bruno-tests`. When a Jira comment is requested, use `writing-ticket-updates`.
Use RateBench's
[verify-tax-behavior](https://github.com/FedTax/ratebench/blob/main/.claude/skills/verify-tax-behavior/SKILL.md)
for authority assessment. Report a missing skill or
conflict before affected work rather than inferring its instructions.

Every expected tax rate, amount, treatment, and effective period must trace to state-published
material or a tax SME's explicit ruling on the ticket. A reporter's expected figure is a
question to investigate, not automatically authority. Cite the source per scenario. Current
API output, snapshot rows, ZipTax, and A/B output are supporting observations only.

Create `V3/Tax/Regression/<TICKET>[-TIC-NNNNN]/` with `folder.bru` and scenario
files, following the repository conventions. Cover each API-observable changed
scenario and guardrail with a representative test; avoid redundant permutations.

Use the accepted audit's state/TIC scope and the fix PR's maintained `Impact radius`
assessment for Bruno coverage. Report any required API scenario or guardrail outside
that scope to Squadron for adjustment. Use the repository skills' linked references
for request tags, PR filters, and offline validation; use full coverage when the
accepted scope is unbounded.

Return the attached schema's PR URL, scenarios with authority, `unwritten`, and `validation`.
Record the assessed attempt URL (`.../actions/runs/<id>/attempts/<n>`) in
`validation.result_reference` so later reruns preserve the pre-deployment baseline.
Finish when authoring and review are complete and CI matches the deployment state:
should-change tests fail before deployment and pass afterward; guardrails pass in both.
An expected pre-deployment failure completes this stage without waiting for deployment.
Keep those tests in CI so they verify the fix after deployment.

Use `failed` for unexpected results requiring correction, such as a failing guardrail.
Use `needs_human` for an unresolved operator or product question that prevents completion;
include the exact question, evidence checked, and missing answer. A pending fix deployment
is expected at this stage. Use
[data sources and evidence](https://github.com/FedTax/txc-sqlserver-database/blob/main/docs/data-evidence.md)
for data gaps and the procedures for accessing the relevant source.
Squadron owns correction routing and human waits. Post Jira prose when requested,
using `writing-ticket-updates`.

When Squadron requests verification after the operator confirms deployment, use
the reported deployment time as the cutoff, or the time Squadron received confirmation
if no deployment time was supplied. Use
[Request a Bruno run](https://github.com/FedTax/txc-bruno/blob/main/.agents/skills/run-bruno-tests/SKILL.md)
to reuse or rerun the current head's matching PR check after that cutoff. Start at
most one new attempt; do not substitute workflow dispatch or a new commit.
Then use [Review a Bruno run](https://github.com/FedTax/txc-bruno/blob/main/.agents/skills/review-bruno-ci/SKILL.md)
to compare it with the saved pre-deployment attempt. Return both attempt URLs,
tested heads, and assessed results. Report remaining failures to Squadron for
correction routing. If the matching check is missing or cannot be rerun, return
the blocker and leave verification pending.
