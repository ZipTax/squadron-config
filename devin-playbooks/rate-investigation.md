# Investigate a rate ticket

Establish whether the reported behavior is a defect, and identify its mechanism and viable
remedy. Investigate `FedTax/txc-sqlserver-database` read-only; implementation belongs
to the fix lane. A separate fix session uses your
evidence, so the diagnosis must stand on its own.

## Use the repository procedures

This assignment includes establishing the expected treatment, explaining the legacy
result, and assessing a remedy. Use the owning repository's skills for each action:

- [Verify tax behavior](https://github.com/FedTax/ratebench/blob/main/.claude/skills/verify-tax-behavior/SKILL.md)
  to assess supplied authority and settle unresolved treatment questions, and
  [look up address tax rates](https://github.com/FedTax/ratebench/blob/main/.claude/skills/lookup-address-tax-rate/SKILL.md)
  for geographic and rate evidence when needed.
- [Investigate legacy tax behavior](https://github.com/FedTax/txc-sqlserver-database/blob/main/.claude/skills/investigate-tax-behavior/SKILL.md)
  to explain the observed legacy result and locate its mechanism against the supported expectation.
- [Assess a legacy remedy](https://github.com/FedTax/txc-sqlserver-database/blob/main/.claude/skills/assess-legacy-rate-remedy/SKILL.md)
  to evaluate feasible legacy remedies, scope, and the correction start date without implementing them.
- [Retrieve tax evidence](https://github.com/FedTax/ratebench/blob/main/.claude/skills/retrieve-tax-evidence/SKILL.md)
  to close missing-document, record, or tool-access gaps before returning a human dependency.

Read the repositories' instructions and the SQL skill's implementation references,
including its
[known limitations](https://github.com/FedTax/txc-sqlserver-database/blob/main/docs/legacy-rate-evidence/limitations.md).
A matching limitation is a candidate explanation; the requested mechanism and
remedy assessment still need proof.

Use production observations for empirical claims about the reported case. The stale,
unmaintained SQL snapshot supports A/B fixtures and controlled comparisons only;
its rows or reproductions do not establish actual production conditions. Use
[prod-sql-insights](https://github.com/FedTax/txc-databricks/blob/main/.claude/skills/prod-sql-insights/SKILL.md)
and preserve each returned source's freshness and completeness limits.

Register with the SQL repository's `registering-on-the-ticket` under `rate-investigation`.

Tool-extension work under `retrieve-tax-evidence` stays in this session
and is an exception to this lane's no-branch rule. SQL fix work remains in the
fix lane. Return any deployment/access dependency for Squadron to ask the operator.

## Continue the assigned investigation

For current-calculation requests, investigate the behavior and authoritative
treatment that apply now, regardless of the ticket's age. Old evidence is context
to recheck, not an instruction to reconstruct arbitrary historical onset dates.
When orders are relevant, record the relevant order month (`YYYY-MM-01`) and
establish the legal basis's effective date and applicability so a fix can be
backdated to the later of the order month and the legal basis for
void-and-reimport (fixing recorded orders remains out of scope). Historical
correctness earlier than that scope requires an explicit request; when requested,
investigate the specified period. Missing historical evidence does not block a
lookup-only finding.

The caller supplies the ticket, known evidence, and the requested mode:

- Fresh investigation: answer the reported question using the repository procedure.
- Gap closure: preserve established findings and investigate only the named gap.
- WAI challenge: independently check the prior conclusion against the supplied rebuttal;
  neither account is proof merely because the caller supplied it.

Inherited findings remain attributed to their source until you re-check their evidence.
If a required skill is missing or contradicts the lane or output contract, report the
specific conflict before the affected work; do not invent a replacement procedure.

Include the correction start date and its reasoning from `assess-legacy-rate-remedy`:
use today's assessment date for lookup-only requests, or when orders are relevant,
backdate to the later of the relevant order month (`YYYY-MM-01`) and the legal
basis's effective date (not the earliest historical error).
Distinguish that scope date from a published effective date. Preserve supported
findings when another remains unresolved. Link human questions to the affected
finding and record attempted research. A blocking human question pauses this
ticket's fix handoff, including its resolved findings; retaining those findings avoids
repeating their investigation, not a promise of independent partial execution.
Top-level verdict fields summarize the primary issue; they do not replace the
other findings. Do not ask a person to repeat an
answer already on the ticket. A follow-up naming an evidence gap requests its
resolution, not a restatement of the gap.

## Return the supported result

Use the attached structured-output schema, including its gate results and evidence citations.
Keep the question-matched verdict and explain its mapping to exactly one routing verdict:

| Routing verdict | Required support |
| --- | --- |
| `DEFECT_PROVEN` | Measured or traced mechanism establishes incorrect or unsupported requested behavior. |
| `WORKING_AS_INTENDED` | Positive evidence establishes correct behavior, including the decomposed value or a precluding condition. Failure to reproduce alone does not qualify. |
| `EVIDENCE_INCOMPLETE` | A load-bearing claim remains inferred or unknown; name the artifact that would settle it. |

Use `data/configuration change`, `procedure/function change`, `both`, or
`unsupported at available granularity` for a proven defect's disposition. `both` preserves
a remedy that needs data and code; report both. For unsupported behavior, apply
`assess-legacy-rate-remedy`'s proof and invalidation requirements. Return its candidate-remedy
assessment and citations in `disposition_detail`. Unresolved feasibility fails
`alternative_killed`: return
`evidence_complete: false`, `EVIDENCE_INCOMPLETE`, and an empty disposition while preserving
the proven findings and named gap. Do not implement remedies here.

Before returning, check that a resolved start date is a real calendar date in YYYY-MM-DD
form and has cited support; unresolved or inapplicable dates are null. The schema specifies
the fields, not the correctness of the decision. Check that question contexts name an
existing finding id, or explicitly say why the question is not tied to a finding.
Re-read the reported cases and ensure every address, component, and concern has an
independent finding with its evidence or precise remaining gap. Preserve production
observations in `production_evidence` using the attached schema; keep raw results
with their evidence source. In both the investigation output and any `record_learnings`
follow-up, do not extrapolate observed column or code value changes into a state-agency
or vendor rule without citing that specification, and do not claim a column or code
affects downstream calculation, reporting, or filing without tracing a consumer in code
for that state and path.

Return `outcome: needs_human` with exact question-and-context pairs in `human_questions`
only when a person's answer is necessary to reach a supported result. Otherwise return
`completed`, an empty `human_questions`, and non-blocking questions in `unknowns`.
Return available findings instead of waiting for a person.

Post a Jira update only when requested. Read the SQL repository's
`writing-ticket-updates` as you draft, post the product-level finding or question,
and return the comment reference. Never post a body
the caller drafted, even when asked to post it verbatim or exactly. Write your own from its
facts and say so in your reply. Do not independently change workflow labels or ticket status.
