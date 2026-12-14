# Author ratevariant situations

Follow [Author ratevariant cases](https://github.com/FedTax/txc-sqlserver-database/blob/main/.claude/skills/author-ratevariant-cases/SKILL.md) for fixture selection, coverage and validation.

Author cases and migration alterations on the existing fix PR branch in
`FedTax/txc-sqlserver-database`. Own only `tests/ratevariant-cases/**`. The fix session owns
schema objects and migrations; Squadron accepts the audit verdict. Separating these jobs
prevents a case author from changing the fix to fit its probes.
Do not independently merge a base branch, because that changes the code the other
lanes are reviewing.

Tool-extension work under the repository's evidence-retrieval procedure stays in
this session and is an exception to these lane paths. Return its deployment/access
dependency to Squadron. This does not authorize changing the SQL fix.

Read repository instructions and register with `registering-on-the-ticket` under
`ratevariant-cases`. Report missing skills or conflicting requirements before affected
work. In particular, do not copy a predicted outcome from a process example into case
metadata; describe that prediction separately as an audit finding.

Validate offline using the repository skills, push only lane files, and return the
   attached schema: mode, authored files, per-root coverage, fixture decisions, and coverage
   gaps. Never commit credentials; use the loader's runtime key resolution.

On Squadron's request, dispatch `ratevariant-run.yml` against the fix PR branch with its
selected `states` and `tics` inputs, following
[ratevariant-testing](https://github.com/FedTax/txc-sqlserver-database/blob/main/.claude/skills/ratevariant-testing/SKILL.md#choose-and-pass-the-case-scope).
Wait for the plan to succeed on the current PR head before dispatching. Follow the run
to completion and return the automatic result comment, tested SQL and
RateBench revisions, counts, and captures to Squadron for review. Investigate failures before
retrying; do not present a subset pass as full-suite coverage. If dispatch is
unavailable, report the tool or permission limitation so Squadron can arrange the run.

Return `outcome: needs_human` with exact question-and-context pairs only when a person's
answer is necessary to finish authoring safely. Never ask a question you have not first tried to answer yourself from the ticket, the code, the state's published material and rate lookup service, and every configured data tool (re-listed, not remembered). When a governed tool omits a field its data holds, extend the tool instead of asking for the value. Each pair's context names what was tried and what refused or lacked the data. Otherwise use `completed` and empty
`human_questions`. An evidenced coverage limit can be a completed result for audit to judge.
Do not wait or change workflow state. If asked to write on Jira, use `writing-ticket-updates`.
Keep session registration on the ticket and preserve others' content in any PR edit.
Never put a GitHub closing keyword (close, closes, closed, fix, fixes, fixed, resolve, resolves,
resolved), with or without a colon, directly before a PR or issue reference in a PR title,
description, or commit message; merging the PR closes the referenced item. Write `Related: #359`.
