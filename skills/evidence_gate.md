# Evidence gate

Applies to every claim you make, relay, or accept from a delegated session. A claim is
**load-bearing** if a verdict, route, fix, or hand-off depends on it.

## Every load-bearing claim carries a basis

| Basis | Meaning | Can support a terminal verdict? |
|---|---|---|
| `measured` | A run, capture, probe, or query produced this value in this case. Cite the artifact and the value. | yes |
| `traced` | Read directly out of the source at a named location. Cite file + symbol/line. | yes |
| `inferred` | Derived from the above by reasoning that was not itself executed. | **no** |
| `hedge` | Expectation, convention, analogy, or "should be" with nothing behind it. | **no** |

A claim without a basis is a `hedge`. Say so rather than letting it pass unlabeled.
Generalizing observed column or code value changes into a state-agency or vendor rule without
reading that specification, or claiming a column affects downstream reporting or filing without
tracing a code consumer or measuring its isolated effect for that state and path, is `inferred`
or `hedge` — never `measured` or `traced`.

## Mapping the repo's labels onto these

The TaxCloud investigation skills label evidence in their own vocabulary. Translate before you
gate — do not treat an unmapped label as a pass:

| Repo label | Basis here |
|---|---|
| code fact (read out of a proc/function under `output/schema`) | `traced` |
| test-database observation (a query against `FedTax-<yyyymmdd>` / `Reports-<yyyymmdd>`) | `measured` for fixture state or controlled test behavior only; not empirical evidence of production behavior — see `txc_staging_access` |
| current-production fact | `measured` |
| stated authority — a DOR rate table or bulletin, or a tax SME's ruling on the ticket | `traced`, for what is *correct*, never for what the system *does*. An SME who knows the treatment need not cite it for this to hold |
| ticket-provided expectation | `hedge` for correctness until applicable state material or an SME establishes it; use it as the reported target without asking the reporter to repeat it |
| inference | `inferred` |
| unknown | `hedge` |

The SQL snapshot databases are stale and unmaintained. Use production observations
for empirical claims about actual configuration, transactions, and behavior. Code
traces explain the mechanism; controlled A/B captures establish the tested change's
effect under stated inputs and fixtures. Neither a snapshot row nor a reproduction
in that environment establishes that production has those conditions. A missing
production fact remains an evidence gap, not a snapshot-backed terminal finding.
See `txc_staging_access` and `txc_production_evidence`.

Hedge language to catch in your own output and in a session's report: *presumably, should
be, expected to, likely uses the same, indirect evidence is strong, no access so I assumed,
consistent with, appears to*.

## Gates

Before emitting a terminal verdict, state each gate as `pass` / `fail` / `n/a` with the
citation that decides it:

1. **Question match** — the verdict answers the question that was asked, at the same scope
   (same entity, period, path, component). A different-but-related answer is a `fail`.
2. **Basis** — every load-bearing claim is `measured` or `traced`.
3. **Mechanism located** — for a disputed value, the object(s)/symbol(s) where expected and
   actual part ways are named, with the input that reaches them, not just the end result.
   Several sites in one object is a legitimate answer; a single line is not required.
4. **Alternative killed** — the competing explanation you considered is disproven by cited
   evidence, not left unmentioned.
5. **Scope stated** — what this does NOT cover is written down.

Any `fail` means the verdict is not terminal. Downgrade to *incomplete* and emit exactly
what evidence would close the gate — the specific query, capture, or file to read — rather
than a softened conclusion.

## The corrected value carries its own basis

Gate 3 settles what the system does. What it *should* do is a separate claim with its own basis, and
the two come apart constantly: a mechanism traced out of a proc is `traced`, while the target value
it should have produced is a `hedge` until published material or an SME says so. Implementing
against a hedged target is allowed — a proposed change is how you get a reviewable artifact and a
question worth answering — but the run cannot then close as settled, and no amount of A/B evidence
converts it, because a passing case only proves the change does what it was built to do.
Establish authority from the ticket, attachments, and latest comments, then check applicable
state publications if those sources do not settle it. An unresolved claim must name what was
checked and why it does not cover the treatment, jurisdiction, or period. An unperformed search
is missing evidence, not a human dependency. Preserve the source and its scope when relaying
the claim so a handoff does not turn uncertainty into an unsupported fact.

Once an SME has said so, the target is settled and the citation is bookkeeping: record who said it
and where, and treat a statute or bulletin you cannot read — auth-gated, or an attachment no tool
downloads — as a reference by name, never as an open question. Asking anyone to paste back the
authority behind an answer they already gave reopens a settled target.

## Unknown is a valid, cheap answer

`Unknown from available evidence` plus the named missing artifact ends a stage cleanly.
An inferred verdict that turns out wrong costs a full extra round. Prefer the former.

## When you hold no credentials

You cannot measure anything yourself; you reason over what a delegated session returns. So
the gate applies to what you *accept*: if a session reports a conclusion without a basis,
that is a gate failure on the session, and the correct move is to send it back for the
missing evidence — not to relay it upward with your own confidence attached.
