skill "devin_code" {
  description  = "Load when you use the code_develop tool in the Devin plugin"
  instructions = load("./skills/devin_code.md")
}

skill "devin_qa" {
  description  = "Load when you use the code_qa tool in the Devin plugin"
  instructions = load("./skills/devin_qa.md")
}

skill "devin_review" {
  description  = "Load when you use the code_review tool in the Devin plugin"
  instructions = load("./skills/devin_review.md")

}

skill "devin_pr_cleanup" {
  description  = "Load when you perform the PR review cleanup cycle"
  instructions = load("./skills/devin_pr_cleanup.md")

}

skill "devin_txc_playbook" {
  description  = "Load when given a Jira ticket for a TaxCloud customer support issue. Delegates to Devin to diagnose root cause, implement a fix, create a PR, and post a structured summary back to Jira."
  instructions = load("./skills/devin_txc_support.md")
}

# ---------------------------------------------------------------------------
# Generic, composable skills. No repo, product, or domain assumptions — usable
# by any mission that delegates work to sessions and gates on their verdicts.
# ---------------------------------------------------------------------------

skill "evidence_gate" {
  description  = "Load whenever you make, relay, or accept a claim that a verdict, route, fix, or hand-off depends on. Defines the measured/traced/inferred/hedge basis labels, the gates a terminal verdict must pass, and why 'unknown' beats an inferred conclusion."
  instructions = load("./skills/evidence_gate.md")
}

skill "delegated_session" {
  description  = "Load when you do your work through a Devin session rather than yourself — you hold no credentials. Covers create-once/resume-after (code_develop then send_message, never a second session), reading results with check_session, and the finding/evidence/location re-brief format."
  instructions = load("./skills/delegated_session.md")
}

skill "session_lane" {
  description  = "Load when more than one session works the same change. Defines file lanes, routing a finding to the lane that owns it, ignoring out-of-lane PR comments, pushing to the existing branch, and keeping coupled artifacts in sync."
  instructions = load("./skills/session_lane.md")
}

skill "ab_audit" {
  description  = "Load when interpreting an A/B (baseline vs variant) run. Green is not a pass and a diff is not a pass: covers predicting from the diff rather than the PR prose, primary positives vs guardrails, diagnosing no-diffs as shadowed/unreachable/not-exercised/masked, fixtures as evidence, noise columns, blast radius, and the exit bar."
  instructions = load("./skills/ab_audit.md")
}

skill "verdict_loop" {
  description  = "Load when a stage can send work back to an earlier lane. Covers preserving the supported verdict, obtaining corrections and reassessing, waiting for human decisions, and handling stage-vs-stage disagreement."
  instructions = load("./skills/verdict_loop.md")
}

skill "question_screen" {
  description  = "Load before asking a human question or accepting one for publication. Verify with Devin that the ticket, attachments, and available evidence do not answer the question; exclude settled or out-of-scope decisions and identify the precise remaining dependency."
  instructions = load("./skills/question_screen.md")
}

skill "blocked_run" {
  description  = "Load when a rate mission resumes from, or ends on, a question that only a person can answer. Screens questions, routes operator choices to native ask-human, and prompts in Slack for answers to Jira product questions."
  instructions = load("./skills/blocked_run.md")
}

skill "rate_checkpoint" {
  description  = "Load when reading, migrating, updating, or closing a rate ticket's current Squadron checkpoint. Defines schema validation and checkpoint_revision handling."
  instructions = load("./skills/rate_checkpoint.md")
}

skill "sme_writeback" {
  description  = "Load when writing back to a ticket read by support, product, or subject-matter experts. Screens proposed questions against available evidence, routes operator decisions through ask-human, and keeps engineering detail on the PR and in the session."
  instructions = load("./skills/sme_writeback.md")
}

skill "learnings_capture" {
  description  = "Load when asking Devin work sessions for difficult-to-discover, worthwhile lessons, assessing their proposals, and delegating accepted documentation writebacks. Most sessions may report nothing worth recording."
  instructions = load("./skills/learnings_capture.md")
}

# ---------------------------------------------------------------------------
# TaxCloud-specific layer. Thin: only what the generic skills above cannot
# know. Operational detail lives in the target repo's own skills.
# ---------------------------------------------------------------------------

skill "txc_rate_audit" {
  description  = "Load with ab_audit when auditing a TaxCloud tax-rate change. What to demand back from the auditing session — cart/import/Reports-ETL agreement, TransactionsWide filing codes not just the rate, decomposed expected values — plus a pointer to the repo's ratevariant-audit skill and its case-law index, which hold the procedure and the precedents."
  instructions = load("./skills/txc_rate_audit.md")
}

skill "rate_investigation" {
  description  = "Load when starting, continuing, or judging a tax-rate investigation. The brief every investigating session gets — read-only lane, limitations check, routing verdict, Jira writeback — and the gates its result must pass before anything routes on it."
  instructions = load("./skills/rate_investigation.md")
}

skill "txc_staging_access" {
  description  = "Load when a stage needs TaxCloud staging data. Distinguishes dated snapshot proof from current production observations; delegates query and fixture mechanics to the repository skills."
  instructions = load("./skills/txc_staging_access.md")
}

skill "txc_production_evidence" {
  description  = "Load when requesting production evidence or resolving a production-tool gap. Delegate query mechanics to prod-sql-insights and route access or deployment needs to the operator."
  instructions = load("./skills/txc_production_evidence.md")
}

skill "bridge" {
  description = "Load to register or resolve a human wait through the bridge."
  instructions = "${load("./skills/bridge.md")}\nConfigured bridge URL: ${vars.bridge_url}\nReady label: ${vars.rate_ready_label}"
  tools = [tools.save_rate_blocker]
}


skill "rate_case" {
  description  = "Load at every rate stage to maintain shared case context and hand off by ticket instead of rebuilding mission inputs."
  instructions = load("./skills/rate_case.md")
}

skill "case_slack" {
  description  = "Load at task start for case communication. For rate missions, load rate_comms instead: it includes these same instructions and tools."
  instructions = load("./skills/case_slack.md")
  tools = [builtins.gateway.post, builtins.gateway.edit, builtins.human.ask]
}

skill "rate_comms" {
  description  = "Load at the start of every rate task, including discovery and read-only checks, before deciding whether to communicate. Includes all case_slack rules and tools plus rate workflow guidance; no separate case_slack load is needed."
  instructions = "${load("./skills/case_slack.md")}\n\n${load("./skills/rate_comms.md")}"
  tools = [builtins.gateway.post, builtins.gateway.edit, builtins.human.ask]
}
