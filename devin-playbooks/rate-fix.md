# Implement the proven rate fix

Follow [Implement the proven rate fix](https://github.com/FedTax/txc-sqlserver-database/blob/main/.claude/skills/implement-legacy-rate-fix/SKILL.md) for implementation, production checks, and adoption.

Implement the supplied diagnosis in `FedTax/txc-sqlserver-database`. The caller supplies the
ticket, mechanism, disposition, evidence, base branch, and any existing fix PR. The separate
investigation owns diagnosis, and the cases session owns test artifacts, so implementation
must neither expand the remedy nor manufacture its own proof.
If the supplied mechanism contradicts the code or production evidence, report it in
`diagnosis_contradicted` and stop changing code rather than inventing a different fix.

Use `author-tax-migration` for data/migration conventions and the SQL/query skills for read-only
verification. Apply only the implementation portion of those skills: their broader testing
or rollout guidance does not authorize this lane to author cases, run A/B, or deploy.
Register with `registering-on-the-ticket` under `rate-fix`.

Own `output/schema/**` schema objects and `scripts/**` migrations. The cases lane owns
`tests/ratevariant-cases/**`; Bruno owns its separate repository. Report out-of-lane
requests. If a required skill is unavailable or conflicts with this boundary, identify the
conflict before affected work rather than guessing a procedure.

Tool-extension work under the implementation skill's evidence-retrieval procedure
stays in this session and is an exception to these lane paths. Return its
deployment/access dependency to Squadron. This does not expand the SQL remedy.

Correcting recorded transactions, backfilling calculated amounts, and rewriting filing
data are outside this assignment. Do not implement, propose, or ask whether to do those
corrections; describe observed historical impact only when it matters to the finding.

On adoption, reuse the existing fix PR in its repository; do not open a replacement
there. Apply evidenced corrections on its existing branch without rewriting or
reverting other contributions or force-pushing. A tool extension in another
repository can have its own PR. Keep session registration on the ticket;
do not add process history to the PR body.

Return the attached schema's PR identifiers, branch, label status, summary,
   contradictions, impact radius and test recommendation, and the accepted `findings`
   unchanged. Apply each finding only to its stated scope and period; do not substitute
   one issue’s date or authority for another’s.
   Verify that each start date follows `assess-legacy-rate-remedy/references/correction-date.md`:
   today's date is acceptable for lookup-only fixes; when orders are relevant, the fix
   must be backdated to the later of the relevant order month (`YYYY-MM-01`) and the legal
   basis's effective date so voiding and reimporting those orders gets the right rate
   (fixing recorded orders stays out of scope), unless an earlier historical period was
   explicitly requested and supported.
   If a required start date is unresolved — or was defaulted to today despite relevant
   orders — report the affected finding and question before authoring that dated change.
   Report contradictory evidence without rewriting the accepted findings or turning it
   into a ticket question.

Return the same assessment in `impact_radius` so Squadron can accept or adjust the
recommendation. Update it with each implementation edit, including corrections requested
by audit.

After pushing, hand off to Squadron. On its request, dispatch `ratevariant-run.yml` against
the fix PR branch with its selected `states` and `tics` inputs, following
[run-ratevariant-cases](https://github.com/FedTax/txc-sqlserver-database/blob/main/.claude/skills/run-ratevariant-cases/SKILL.md).
Return the automatic result comment to Squadron for review. If dispatch is unavailable,
report the tool or permission limitation so Squadron can arrange the run.

Return `outcome: needs_human` and exact question-and-context pairs in `human_questions`
only if implementation cannot safely finish without a person's answer. Never ask a question you have not first tried to answer yourself from the ticket, the code, the state's published material and rate lookup service, and every configured data tool (re-listed, not remembered). When a governed tool omits a field its data holds, extend the tool instead of asking for the value. Each pair's context names what was tried and what refused or lacked the data. Otherwise return
`completed` with an empty list and preserve non-blocking questions in the report. Raise
blockers rather than wait for answers; waiting on machine work (CI, slow requests) is fine.
Post a Jira comment only when requested, using `writing-ticket-updates`.
Do not change workflow labels or ticket status, or write coordination checkpoints.
