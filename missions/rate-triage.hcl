mission "rate_triage" {
  max_parallel = 10

  commander {
    model = models.anthropic.claude_opus_4_7

    compaction {
      token_limit    = 250000
      turn_retention = 3
    }

    # A stage result is structured output + Devin's last message + PR links, not
    # the raw transcript, so it is small. Raise this only if the devin plugin is
    # configured with raw_messages = "true" (see plugins.hcl).
    tool_response {
      max_tokens = 32000
    }
  }

  # Discovery and assessment precede implementation so a fix starts from an explicit verdict.
  # Session lifecycle, human waits, and checkpoint rules live in the attached skills.
  # See docs/rate-ticket-orchestration.md for the cross-mission lifecycle and phase ownership.
  memories = [memories.rate_checkpoint, memories.rate_resume_state]

  # Cross-mission routes select the entry and supply accepted context; rate_case also retains
  # that context for continuation and recovery.

  agents = [
    agents.session_scout,
    agents.taxcloud_legacy_sql_investigator
  ]

  # ---------------------------------------------------------------------------
  # Inputs — a Slack bot or the Jira automation fires this mission with a ticket
  # key. This is the chain's front door; rate_fix and rate_finalize are entered
  # by route with the case state filled in, not by a human.
  # ---------------------------------------------------------------------------

  input "start_event_id" {
    type = "string"
    default = ""
    description = "Stable bridge start identity; empty for ordinary mission starts."
  }
  input "blocker_id" {
    type = "string"
    default = ""
  }
  input "blocker_generation" {
    type = "number"
    default = 0
  }
  input "entry_stage" {
    type = "string"
    default = ""
    description = "Recorded triage continuation stage; empty uses ordinary discovery."
  }
  input "issue" {
    type        = "string"
    description = "Ticket key for the rate fix (e.g. DEV-7282)."
  }

  input "repo_url" {
    type        = "string"
    description = "Repo the fix lands in."
    default     = "https://github.com/FedTax/txc-sqlserver-database"
  }

  input "base_branch" {
    type        = "string"
    description = "Base branch the PR targets."
    default     = "main"
  }

  input "wip_investigation_session_id" {
    type        = "string"
    description = "Optional override: an in-flight Devin session discover_sessions must treat as the one to continue, when a human or an automation knows something the ticket-tag search cannot. Blank = discovery decides from the tagged sessions it finds."
    default     = ""
  }

  input "stale_investigation_session_id" {
    type        = "string"
    description = "Optional override: an expired/archived Devin session discover_sessions must treat as terminated context to carry forward rather than as resumable. Blank = discovery decides from the tagged sessions it finds."
    default     = ""
  }

  input "wai_challenge" {
    type        = "string"
    description = "Optional authoritative challenge from a prior run — a working-as-intended conclusion that rate_finalize's verify_wai refuted, with the rebuttal and an instruction to re-investigate skeptically and annotate the prior Jira comment. Present = discovery routes to confirm_wai. Blank on a first run."
    default     = ""
  }

  input "wai_refire_count" {
    type        = "number"
    description = "How many times this ticket has been re-fired after a working-as-intended refute. Caps the investigation<->verify standoff: rate_finalize's verify_wai will not re-fire once this is >= 1, so it is carried across the boundary rather than recomputed."
    default     = 0
  }

  # Allow triggering via webhook - Triage Bot uses this to auto-attempt rate tickets
  trigger {
    # Set explicitly so the path survives a mission rename: "/ratevariant" is
    # what the triage bot's `squadron:ratevariant` cell posts to, and what the
    # Bridge delivery replaces the legacy Jira comment trigger at rollout.
    webhook_path = "/ratevariant"
    secret       = vars.ratevariant_webhook_secret
  }

  task "discover_sessions" {
    objective = <<-EOT
      Slack communication is permitted only at the points below. No other posts, edits,
      or human asks. Carry the applicable permission into every call_agent assignment;
      if it needs no communication, say "No Slack communication."
      Load rate_comms at task start so its restrictions govern every communication decision.

      - Section 2: create or restore the root and set its status. No thread posts or human asks.

      # 1. Validate the start event

      Before routing or side effects, if start event "${inputs.start_event_id}" is nonempty,
      apply blocked_run with blocker "${inputs.blocker_id}" and generation
      ${inputs.blocker_generation}. Load the current checkpoint, reject stale or completed
      events, and durably claim this event before continuing interrupted work.
      If that check rejects the event, end this run without selecting a downstream route.

      # 2. Restore the case and Slack root

      Use `squadron-rates` as the initial channel when creating the root.

      Apply rate_case for ${inputs.issue}. Use rate_comms with status ":mag: Triaging" for a
      new case; retain the recorded status on resumption. Recover slack.root_message_id and
      the saved root text from the checkpoint before any update; edit that message when its ID
      exists. Preserve both for downstream assignments. Save accepted state before routing.

      Choose the entry for ${inputs.issue}; do not create/message a session or investigate tax
      behavior.
      Repository: ${inputs.repo_url}; base branch: ${inputs.base_branch}. Read the WAI refire
      count from the case, using ${inputs.wai_refire_count} only for legacy recovery.

      # 3. Inspect existing work

      Apply delegated_session for candidate validation, resumability, and provenance.
      Read the Jira Devin Sessions field ${vars.jira_sessions_field} using getJiraIssue with
      cloudId "${vars.jira_cloud_id}". Extract its tag/URL lines from the ADF paragraphs. Only
      if that field is empty, absent, or refused, fall back to find_sessions(tags: ["${inputs.issue}"]).
      Check candidate sessions for actual lane work and verdicts; a writeback-only session is
      never an investigation owner. A refused read is not evidence that no session exists.

      # 4. Assess ownership

      Honor explicit inputs: live override "${inputs.wip_investigation_session_id}", terminated
      context override "${inputs.stale_investigation_session_id}", WAI challenge "${inputs.wai_challenge}" or the saved context.wai_challenge.
      Otherwise keep the checkpoint's exact lane owner; discovery ranking is only for a lane
      without recorded ownership. Record other candidates and disagreements without blending
      reports. If indexes fail, check recorded ids and label unverified checkpoint facts recorded;
      only with no usable history or checkpoint may you start blind, history_provenance none.

      Honor recorded entry stage "${inputs.entry_stage}" after validating checkpoint ownership.
      For a fix-lane resumption, recover mechanism, disposition, affected_roots, per-issue findings, and cited evidence
      from the checkpoint and its recorded investigation report. Reading that accepted report
      restores the handoff; it does not require a fresh investigation or a messageable author.

      # 5. Finish discovery

      Apply blocked_run's trigger-label entry step using editJiraIssue label removal only.
      The selected work stage delegates interpretation of new answers; discovery does not decide
      whether a tax or product question is settled.

      For an active case, prefer its downstream resume stage (develop, author_tests, audit,
      bruno_tests, record_learnings, or review_followup) when its verdict and required artifacts remain valid. Carry its state
      and selected entry forward. If contradictory or incomplete, leave resume_stage blank and
      explain why investigation must reconsider the premise. Otherwise select one entry mode:

      - confirm_wai: a WAI challenge is present or a prior verify-wai result refuted WAI; preserve
        the rebuttal and evidence in prior_context.
      - continue: the chosen investigation owner is messageable.
      - forward: its report is readable but the owner is terminated/expired; preserve attribution.
      - start: no investigation owner is known.

      Leave the answer assessment to the routed stage. Do not mine PR descriptions for
      workflow state; use artifact links and returned session evidence to identify the fix.
    EOT
    agents = [agents.session_scout]

    output {
      field "entry_mode" {
        type        = "string"
        description = "start | confirm_wai | continue | forward. Exactly one; it is what the router acts on when resume_stage is blank."
        required    = true
      }
      field "resume_stage" {
        type        = "string"
        description = "develop | author_tests | audit | bruno_tests | record_learnings | review_followup, when the checkpoint's accepted result and the selected stage's required artifacts remain usable. develop can resume before a PR exists. Blank when the recorded state cannot support resumption."
        required    = false
      }
      field "investigation_session_id" {
        type        = "string"
        description = "The one session the chosen mode applies to: to continue, or to read for context. Blank on start."
        required    = false
      }
      field "session_state" {
        type        = "string"
        description = "That session's state as check_session reports it, and whether it can still be messaged — this is what separates continue from forward. Blank on start."
        required    = false
      }
      field "prior_verdict" {
        type        = "string"
        description = "A verdict the read already found in that session, if it reached one, so the assessing stage can take it rather than re-running an investigation that is already done. Blank when none."
        required    = false
      }
      field "existing_pr" {
        type        = "string"
        description = "A fix PR for THIS ticket that some prior session already opened. State, not a mode: the fix exists and its A/B coverage may not. Blank when there is none."
        required    = false
      }
      field "prior_context" {
        type        = "string"
        description = "Established findings and remaining questions attributed to each source session; include any WAI challenge and its evidence without weakening it. Blank when no prior context exists."
        required    = false
      }
      field "checkpoint" {
        type        = "string"
        description = "The validated rate_checkpoint/<TICKET>.yaml record verbatim, or blank if absent. The routed stage owns answer assessment; discovery does not add domain conclusions to this record."
        required    = false
      }
      field "sessions_found" {
        type        = "string"
        description = "The sessions found for this ticket — id, stage tag, state, and which source named it (the ticket's Devin Sessions field or the tag search) — and one line on why the chosen one was chosen over the others. Where a read was refused rather than empty, say so instead of reporting no history."
        required    = true
      }
      field "history_provenance" {
        type        = "string"
        description = "How you came to know this ticket's session history, always stated: read (a source answered — the ticket's sessions field, the tag search, or both — and the session reads went through; name which, since a field-only read cannot see sessions that predate it), recorded (every source was refused and you fell back to the checkpoint's ids and states — name what was refused), or none (refused with no checkpoint to fall back on, so the mode is start and was chosen blind). Downstream needs this, because a verdict reached without knowing whether another session is already on the ticket carries that caveat, and it is an operational fact about our run rather than a finding about the tax behavior."
        required    = true
      }
    }

    router {
      route {
        target    = missions.rate_fix
        condition = <<-EOT
          resume_stage is develop, author_tests, audit or bruno_tests - set entry_stage = resume_stage.
          Recover the accepted diagnosis, complete per-issue findings, evidence, artifacts, and
          Devin session ownership from the checkpoint and recorded reports. Preserve that context
          through rate_case and supply the destination inputs from it. Map artifacts.fix_pr.url
          to existing_pr; develop may resume before a PR exists.
        EOT
      }
      route {
        target    = missions.rate_finalize
        condition = <<-EOT
          resume_stage is record_learnings or review_followup - set entry_stage = resume_stage.
          Recover the accepted verdict, close_reason, complete findings, evidence, outstanding
          questions, PRs, and Devin session ownership from the checkpoint and recorded reports.
          Preserve that context through rate_case and supply the destination inputs from it;
          map artifacts.fix_pr.url to fix_pr_url and artifacts.bruno_pr.url to bruno_pr_url.
          A review resumption also retains saved feedback, assessed heads, and pending work.
        EOT
      }
      route {
        target    = tasks.confirm_wai
        condition = "entry_mode == confirm_wai — a prior working-as-intended conclusion is under challenge, so it gets an independent re-investigation rather than a resumption of the session that reached it."
      }
      route {
        target    = tasks.continue_investigation
        condition = "entry_mode == continue — a messageable investigation session exists for this ticket, so it continues in that session; a new one would re-derive its context and may answer differently."
      }
      route {
        target    = tasks.forward_investigation
        condition = "entry_mode == forward — an investigation session exists but is terminated/archived, so its findings are carried into a fresh session instead of being re-derived from zero."
      }
      route {
        target    = tasks.start_investigation
        condition = "entry_mode == start — nothing has investigated this ticket, so start fresh."
      }
    }

  }

  # ---------------------------------------------------------------------------
  # Tasks — the four investigation entries. Dynamic targets (no depends_on), so
  # only the one discover_sessions routes to runs. They differ ONLY in how the
  # session is obtained; the brief they give it and the gates its result must
  # pass are shared, and live in the rate_investigation skill. Each pushes into
  # assess_investigation, which owns the verdict and the routing — conditional
  # fan-in, so the verdict schema and the four downstream routes exist once
  # instead of four times drifting apart.
  # ---------------------------------------------------------------------------

  task "start_investigation" {
    objective = <<-EOT
      Slack communication is permitted only at the points below. No other posts, edits,
      or human asks. Carry the applicable permission into every call_agent assignment;
      if it needs no communication, say "No Slack communication."
      Load rate_comms at task start so its restrictions govern every communication decision.

      - Section 1: root status only. No thread posts or human asks; assessment handles dependencies.

      # 1. Restore the case and publish the stage status

      Apply rate_case for ${inputs.issue} at `start_investigation`.
      Use rate_comms to publish root status ":mag: Investigating".

      Establish a read-only investigation of ${inputs.issue} using the rate_investigation skill.

      # 2. Delegate to Devin

      Call plugins.devin.code_develop on ${inputs.repo_url}, with
      !rate_investigation in the task, `prompt_mode: "raw"`, and tags `["${inputs.issue}", "rate-investigation"]`.
      Supply the ticket, reported scope, and any evidence from discovery. Use a title naming the
      reported behavior. If discovery could not establish prior history, tell Devin that existing
      work may be unknown; do not turn this operational caveat into a requested ticket update.

      # 3. Assess and finish

      Collect the result through check_session. Apply rate_investigation's evidence and completion
      criteria; ask for any missing support. Assessment handles the accepted verdict and next route.
      Hand findings to assess_investigation for the root Cause update.
    EOT
    agents  = [agents.taxcloud_legacy_sql_investigator]

    output {
      field "investigation_session_id" {
        type        = "string"
        description = "Devin session id that ran the investigation, resumed later via send_message rather than recreated."
        required    = true
      }
      field "result" {
        type        = "string"
        description = "What the session reported: its verdict, the mechanism, the evidence behind each load-bearing claim, and its explicit unknowns. The assessing stage judges this against the gates."
        required    = true
      }
    }

    send_to = [tasks.assess_investigation]
  }

  task "confirm_wai" {
    objective = <<-EOT
      Slack communication is permitted only at the points below. No other posts, edits,
      or human asks. Carry the applicable permission into every call_agent assignment;
      if it needs no communication, say "No Slack communication."
      Load rate_comms at task start so its restrictions govern every communication decision.

      - Section 1: root status only. No thread posts or human asks; assessment handles dependencies.

      # 1. Restore the case and publish the stage status

      Apply rate_case for ${inputs.issue} at `confirm_wai`.
      Use rate_comms to publish root status ":mag: Investigating".

      Re-examine the challenged working-as-intended conclusion for ${inputs.issue} independently.

      # 2. Delegate to Devin

      Create a fresh session through plugins.devin.code_develop on
      ${inputs.repo_url}, with !rate_investigation in the task, `prompt_mode: "raw"`, and tags
      `["${inputs.issue}", "rate-investigation", "wai-challenge"]`. Use a title naming the disputed behavior.
      Supply the ticket, prior conclusion, and rebuttal as claims to test against code and data:
      %{ if inputs.wai_challenge != "" ~}
      ${inputs.wai_challenge}
      %{ else ~}
      Use the challenge and evidence in discover_sessions' prior_context.
      %{ endif ~}
      Ask for read-only investigation using rate_investigation's brief. Do not assume either
      account is correct. Ask Devin to annotate the prior Jira conclusion as under investigation
      using writing-ticket-updates, so readers do not mistake it for a settled answer.

      # 3. Assess and finish

      Collect the result with check_session and apply rate_investigation's acceptance criteria.
      Assessment handles the supported verdict and routing.
      Hand findings to assess_investigation for the root Cause update.
    EOT
    agents  = [agents.taxcloud_legacy_sql_investigator]

    output {
      field "investigation_session_id" {
        type        = "string"
        description = "Devin session id of the fresh re-investigation — not the challenged session."
        required    = true
      }
      field "result" {
        type        = "string"
        description = "What the session reported: its verdict, the mechanism, the evidence behind each load-bearing claim, and whether the challenged conclusion survived."
        required    = true
      }
    }

    send_to = [tasks.assess_investigation]
  }

  task "continue_investigation" {
    objective = <<-EOT
      Slack communication is permitted only at the points below. No other posts, edits,
      or human asks. Carry the applicable permission into every call_agent assignment;
      if it needs no communication, say "No Slack communication."
      Load rate_comms at task start so its restrictions govern every communication decision.

      - Section 1: root status only. No thread posts or human asks; assessment handles dependencies.

      # 1. Restore the case and publish the stage status

      Apply rate_case for ${inputs.issue} at `continue_investigation`.
      Use rate_comms to publish root status ":mag: Investigating".

      Finish the investigation of ${inputs.issue} in the Devin session selected by discovery.

      # 2. Work with Devin

      Call check_session first. If work remains, send_message with only the
      unanswered question and new evidence, following rate_investigation and delegated_session.
      Do not repeat the full investigation brief. If the selected session is no longer messageable,
      report the discovery discrepancy rather than silently replacing it on this continuation path.

      # 3. Assess and finish

      Reuse an already supported result without restarting work. Otherwise collect the follow-up
      and apply rate_investigation's acceptance criteria before handing it to assessment.
      Hand findings to assess_investigation for the root Cause update.
    EOT
    agents  = [agents.taxcloud_legacy_sql_investigator]

    output {
      field "investigation_session_id" {
        type        = "string"
        description = "The session that was continued — the same id discover_sessions identified, never a new one."
        required    = true
      }
      field "result" {
        type        = "string"
        description = "What the session concluded: verdict, mechanism, evidence, unknowns — whether it was already there on the read or came from the follow-up."
        required    = true
      }
    }

    send_to = [tasks.assess_investigation]
  }

  task "forward_investigation" {
    objective = <<-EOT
      Slack communication is permitted only at the points below. No other posts, edits,
      or human asks. Carry the applicable permission into every call_agent assignment;
      if it needs no communication, say "No Slack communication."
      Load rate_comms at task start so its restrictions govern every communication decision.

      - Section 1: root status only. No thread posts or human asks; assessment handles dependencies.

      # 1. Restore the case and publish the stage status

      Apply rate_case for ${inputs.issue} at `forward_investigation`.
      Use rate_comms to publish root status ":mag: Investigating".

      Use the prior investigation of ${inputs.issue} without losing its findings when the original
      Devin session can no longer be messaged.

      # 2. Work with Devin

      Read the selected report with check_session. Reuse it when its cited
      evidence settles the question. If gaps remain, create a read-only session through
      plugins.devin.code_develop on ${inputs.repo_url}, with !rate_investigation in the task,
      `prompt_mode: "raw"`, and tags `["${inputs.issue}", "rate-investigation"]`. Supply the attributed report
      and the specific gaps, following rate_investigation; do not ask for a restart from zero.

      # 3. Assess and finish

      Apply rate_investigation's acceptance criteria. Keep inherited claims attributed until
      Devin checks their evidence. Hand the result to assessment with the actual session ownership
      and resumability described by the output contract.
      Hand findings to assess_investigation for the root Cause update.
    EOT
    agents  = [agents.taxcloud_legacy_sql_investigator]

    output {
      field "investigation_session_id" {
        type        = "string"
        description = "The session whose verdict is being returned: the new one, or the terminated one when its conclusion already settled the question."
        required    = true
      }
      field "session_messageable" {
        type        = "boolean"
        description = "Whether the returned session can still be messaged. False when the terminated session's verdict stood and its id is what is being returned — downstream stages must then treat the report as the whole record instead of sending to a dead session."
        required    = true
      }
      field "result" {
        type        = "string"
        description = "The verdict, mechanism, evidence and unknowns, and which of them are inherited from the terminated session versus established by the new one."
        required    = true
      }
    }

    send_to = [tasks.assess_investigation]
  }

  # ---------------------------------------------------------------------------
  # Task — assess_investigation. Conditional fan-in from whichever entry ran, so
  # the gates, the verdict schema and the downstream routes exist exactly once —
  # a verdict means the same thing regardless of how the case came in. Judges an
  # investigation it did not run; no session is created here either.
  # ---------------------------------------------------------------------------

  task "assess_investigation" {
    objective = <<-EOT
      Slack communication is permitted only at the points below. No other posts, edits,
      or human asks. Carry the applicable permission into every call_agent assignment;
      if it needs no communication, say "No Slack communication."
      Load rate_comms at task start so its restrictions govern every communication decision.

      - Section 1: root status. Section 3: accepted Cause and a screened human dependency via blocked_run.

      # 1. Restore the case and publish the stage status

      Apply rate_case for ${inputs.issue} at `assess_investigation`.
      Use rate_comms to publish root status ":mag: Investigating".

      Decide whether the investigation of ${inputs.issue} supports a disposition.
      Repository: ${inputs.repo_url}; base branch: ${inputs.base_branch}. Read the WAI refire
      count from the case, using ${inputs.wai_refire_count} only for legacy recovery.

      # 2. Obtain and assess evidence

      Retrieve the Devin result with check_session and apply rate_investigation.
      Use Devin's per-issue findings as the requirement. Recover older reports through
      delegated_session before accepting the handoff; return unfinished research to Devin.
      Confirm the selected session actually investigated: a comment-only session is a discovery
      error, not evidence that an investigation found nothing. Ask Devin bounded questions for
      missing or contradictory support. Use delegated_session when the original session cannot
      answer; do not infer a verdict from a summary.

      For an existing fix PR, also check its owner's resumability so implementation can adopt the
      PR if needed. Query discovery's structured output and the investigation result to preserve
      the known PR even when its owner is unavailable. Preserve the strength of the findings and
      all outstanding questions.

      # 3. Finish or pause

      Before routing an accepted investigation, use rate_comms to replace the root's provisional
      Cause with the established problem and its effect, preserving remaining uncertainty.
      Keep the detailed product-language investigation explanation on Jira; do not post
      a separate investigation summary in Slack.

      Use the declared routes for a supported result. A proven unsupported disposition needs the
      limitation writeback described in rate_investigation. On EVIDENCE_INCOMPLETE, keep this
      task open and have the investigator obtain the missing evidence, then reassess. Use
      rate_case to assign further executable work. This finding prevents downstream routing
      while evidence remains incomplete; it does not by itself authorize ending the task.
      Use txc_production_evidence for production-tool gaps and blocked_run for the resulting
      operator dependency. Before accepting unavailable production evidence whose closure names
      data no available tool returns (an unread table or an omitted field), confirm Devin opened
      the tool-extension PR or established that the table is not replicated; denied access to an existing tool is an access
      dependency instead. Use sme_writeback for supported product findings or questions.
      For a blocking dependency, delegate blocked_run to this task's agent: screen the
      question, put unresolved product questions on Jira, then call builtins.human.ask
      without timeout_seconds. Keep this task open while the agent waits for the answer.
      Have Devin assess the answer and continue the investigation within this task; ask
      again if a necessary decision remains unresolved. Posting to Slack or saving a
      checkpoint does not satisfy that wait. End needs_human only under blocked_run's
      unresolved-ask exit conditions, saving the investigation entry and confirming any
      required bridge registration. Preserve insufficient_production_evidence when the data
      cannot support a conclusion.
    EOT
    agents = [agents.taxcloud_legacy_sql_investigator]

    output {
      field "outcome" {
        type        = "string"
        description = "completed | needs_human — assess Devin’s result; needs_human requires an ended unresolved live ask and recorded blocked_run fallback, not merely a question in that result."
        required    = true
      }
      field "human_questions" {
        type        = "string"
        description = "The session's question-and-context pairs. Empty when outcome is completed."
        required    = true
      }
      field "verdict" {
        type        = "string"
        description = "DEFECT_PROVEN | WORKING_AS_INTENDED | EVIDENCE_INCOMPLETE"
        required    = true
      }
      field "evidence_complete" {
        type        = "boolean"
        description = "Whether every load-bearing claim is measured or traced with a citation, and the question-match, mechanism-located, and alternative-killed gates pass. False forces escalation."
        required    = true
      }
      field "working_as_intended" {
        type        = "boolean"
        description = "True if the investigation concluded the current behavior is already correct."
        required    = true
      }
      field "disposition" {
        type        = "string"
        description = "Remediation disposition when a defect is proven: data/configuration change | procedure/function change | both | unsupported at available granularity. 'Both' covers a migration and a procedure change. Unsupported is terminal only when Devin's remediation proof passes rate_investigation's report acceptance criteria; an unresolved alternative means EVIDENCE_INCOMPLETE and a blank disposition. An accepted unsupported result stops fix work and marks the ticket new-rate-engine and Blocked."
        required    = false
      }
      field "mechanism" {
        type        = "string"
        description = "What is wrong and where expected and actual part ways — the object(s)/symbol(s), the input that reaches them, and both values. May legitimately be several sites in one object rather than a single line."
        required    = false
      }
      field "affected_roots" {
        type        = "string"
        description = "Procedures/functions the defect appears to implicate, and for a data defect the tables/rows. A briefing hint for the fix and a cross-check on coverage — NOT the coverage checklist, which the ratevariant plan comment derives from the callgraph at the head SHA."
        required    = false
      }
      field "evidence" {
        type        = "string"
        description = "The evidence chain: each load-bearing claim with its basis (measured|traced) and citation (file+symbol, or query+values)."
        required    = true
      }
      field "production_evidence" {
        type        = "string"
        description = "The typed production observations: status, ticket gap outcome, bounded scope/query, result summary, and limitations. Empty list when production was not queried."
        required    = true
      }
      field "findings" {
        type        = "string"
        description = "Devin’s per-issue findings array, serialized as JSON and preserved unchanged from the accepted report; recover from that report on resume."
        required    = false
      }
      field "unknowns" {
        type        = "string"
        description = "What remains unproven, and for EVIDENCE_INCOMPLETE the exact artifacts that would close each gap."
        required    = false
      }
      field "limitation_class" {
        type        = "string"
        description = "On the unsupported disposition only: which limitations.md entry (a ticket carrying the new-rate-engine label) the proven mechanism matched, so record_learnings files this ticket as an instance under it. Blank otherwise."
        required    = false
      }
      field "existing_pr" {
        type        = "string"
        description = "Existing fix PR URL from discovery or the investigation result, carried unchanged into rate_fix.existing_pr. Preserve the link even if its session or branch is unknown. Blank only when no existing PR is known."
        required    = false
      }
      field "fix_session_id" {
        type        = "string"
        description = "On an existing fix PR only: the session that opened it. Blank when there is no such PR, or when its session cannot be identified."
        required    = false
      }
      field "fix_session_messageable" {
        type        = "boolean"
        description = "On an existing fix PR only: whether fix_session_id can still be messaged. False (or unknown) sends the mission through develop to adopt that PR, because audit routes fixes to the owning session and cannot create one."
        required    = false
      }
      field "investigation_session_id" {
        type        = "string"
        description = "Devin session id that holds the investigation, resumed later via send_message rather than recreated."
        required    = true
      }
      field "session_messageable" {
        type        = "boolean"
        description = "Whether investigation_session_id can still be messaged. False when the verdict was carried forward from a terminated session: audit and record_learnings must then work from its report, or start a session of their own, rather than sending to a dead id."
        required    = true
      }
      field "investigation_summary" {
        type        = "string"
        description = "One-line summary of the verdict and its basis."
        required    = true
      }
    }

    router {
      route {
        target    = missions.rate_fix
        condition = <<-EOT
          outcome == completed AND verdict == DEFECT_PROVEN AND evidence_complete == true
          AND disposition != 'unsupported at available granularity' — enter author_tests if
          existing_pr has a messageable owner, or develop otherwise. Use the accepted assessment,
          including the diagnosis, complete findings, production evidence, and existing work.
          Preserve it through rate_case and populate the destination inputs; map
          session_messageable to investigation_messageable. Carry the existing fix PR and
          its recorded owner so continuing work does not start a duplicate implementation.
        EOT
      }
      route {
        target    = missions.rate_finalize
        condition = <<-EOT
          outcome == completed AND evidence_complete == true AND (verdict == WORKING_AS_INTENDED OR (verdict == DEFECT_PROVEN
          AND disposition == 'unsupported at available granularity')) — enter verify_wai for
          WORKING_AS_INTENDED or record_learnings for the unsupported result, with close_reason
          naming that decision. Carry findings unchanged and preserve the accepted evidence,
          questions, and session ownership through rate_case. Populate the destination inputs;
          map session_messageable to investigation_messageable, existing_pr to fix_pr_url,
          and unknowns to open_questions.
        EOT
      }
      # `needs_human` exits only after the live ask ends unresolved and fallback is recorded.
      # EVIDENCE_INCOMPLETE cannot route onward as a supported finding.
    }
  }
}
