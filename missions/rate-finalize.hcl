mission "rate_finalize" {
  max_parallel = 10

  commander {
    model = models.anthropic.claude_opus_4_7

    compaction {
      token_limit    = 250000
      turn_retention = 3
    }

    tool_response {
      max_tokens = 32000
    }
  }

  # Finalization verifies WAI claims, records lessons, and keeps operator review open.
  # Enter from triage for an unverified WAI claim or supported-but-unimplementable defect,
  # or from rate_fix after Bruno completion or an audit no-op. Saved work can resume review.
  #   enter_finalize -> verify_wai | record_learnings | review_followup
  #   verify_wai -> rate_triage (refuted, at most one re-fire) | record_learnings (confirmed)
  #   record_learnings -> review_followup
  # Review directs existing Devin sessions within the task, rather than routing backward.
  # See docs/rate-ticket-orchestration.md for interactions across all rate missions.
  memories = [memories.rate_case_log, memories.rate_checkpoint]

  # Cross-mission routes select the entry and supply accepted context; rate_case also retains
  # that context for continuation and recovery.

  agents = [
    agents.session_scout,
    agents.taxcloud_legacy_sql_reviewer,
    agents.learnings_curator
  ]

  # ---------------------------------------------------------------------------
  # Inputs — the typed handoff from rate_triage or rate_fix. Task outputs do not
  # cross a mission boundary, so the close-out's material is declared here.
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
  input "issue" {
    type        = "string"
    description = "Ticket key for the rate fix (e.g. DEV-7282)."
  }

  input "repo_url" {
    type        = "string"
    description = "Repo the fix landed in (or would have)."
    default     = "https://github.com/FedTax/txc-sqlserver-database"
  }

  input "base_branch" {
    type        = "string"
    description = "Base branch a write-back PR targets. Blank lets Devin use the repo default."
    default     = ""
  }

  input "entry_stage" {
    type        = "string"
    description = "verify_wai | record_learnings | review_followup. verify_wai checks an unverified working-as-intended claim; record_learnings follows accepted work, including a confirmed WAI claim, unsupported remedy, or completed fix audit; review_followup resumes operator review after lessons."
  }

  input "close_reason" {
    type        = "string"
    description = "Why the case arrived here, in a phrase: 'fix audited SATISFACTORY and bruno regression authored', 'audit FIX_IS_NO_OP', 'proven but unsupported at available granularity', 'working as intended', or the stage a prior run blocked at. Context for asking the work sessions about their discoveries; no disposition by itself requires a learning writeback."
    default     = ""
  }

  input "verdict" {
    type        = "string"
    description = "The verdict this case ends on, in the vocabulary of whichever mission sent it: DEFECT_PROVEN, WORKING_AS_INTENDED (rate_triage), SATISFACTORY, FIX_IS_NO_OP (rate_fix's audit)."
    default     = ""
  }

  input "mechanism" {
    type        = "string"
    description = "What was wrong and where expected and actual parted ways. The mechanism class is what the case log is keyed on and what recurrence is judged against."
    default     = ""
  }

  input "disposition" {
    type        = "string"
    description = "The remediation disposition: data/configuration change | procedure/function change | both | unsupported at available granularity. The last one makes recording mandatory."
    default     = ""
  }

  input "limitation_class" {
    type        = "string"
    description = "On the unsupported disposition only: which limitations.md entry (a ticket carrying the new-rate-engine label) the proven mechanism matched, so this ticket is filed as an instance under it rather than as a new class. Blank otherwise."
    default     = ""
  }

  input "evidence" {
    type        = "string"
    description = "The evidence chain behind the verdict — each load-bearing claim with its basis and citation. What makes a recorded learning citable; an uncitable one is worse than none."
    default     = ""
  }

  input "production_evidence" {
    type        = "string"
    description = "Typed governed-production observations carried from investigation. Preserve these in a retained checkpoint so a later run does not reinterpret an unavailable or incomplete read as proof of absence."
    default     = "[]"
  }

  input "findings" {
    type        = "string"
    description = "Accepted per-issue investigation findings as JSON; recover from the recorded report on older resumptions."
    default     = ""
  }

  input "audit_findings" {
    type        = "string"
    description = "From rate_fix: the confirmed bugs, dead/shadowed branches, wrong-value diffs and path inconsistencies, each with the case result that demonstrated it. Blank when no A/B ran."
    default     = ""
  }

  input "open_questions" {
    type        = "string"
    description = "Outstanding questions and coverage limits from the upstream work. Finalization distinguishes a closure-blocking human question from a non-blocking follow-up or an intentionally unwritten scenario before deciding whether to retain a blocker."
    default     = ""
  }

  input "fix_pr_url" {
    type        = "string"
    description = "The fix PR, when one exists. Blank on a working-as-intended or unsupported close-out."
    default     = ""
  }

  input "bruno_pr_url" {
    type        = "string"
    description = "The txc-bruno regression PR, when one was authored. Blank otherwise."
    default     = ""
  }

  input "investigation_session_id" {
    type        = "string"
    description = "The session holding the investigation. verify_wai passes it back as wip_investigation_session_id if it re-fires; record_learnings requests any supported reusable findings. Blank when none survives."
    default     = ""
  }

  input "investigation_messageable" {
    type        = "bool"
    description = "Whether investigation_session_id can still be messaged. False means work from its report instead of sending to a dead id, per delegated_session."
    default     = false
  }

  input "fix_session_id" {
    type        = "string"
    description = "The session that owned the fix, for the learnings ask. Blank when no fix was written."
    default     = ""
  }

  input "cases_session_id" {
    type        = "string"
    description = "The case-authoring session, for the learnings ask. Blank when no cases were authored."
    default     = ""
  }

  input "bruno_session_id" {
    type        = "string"
    description = "The Bruno session, for the learnings ask. Blank when Bruno did not run."
    default     = ""
  }

  input "wai_refire_count" {
    type        = "number"
    description = "How many times this ticket has already been re-fired after a working-as-intended refute. verify_wai will not re-fire once this is >= 1: two rounds of disagreement is a human decision, and this counter is the only thing that ends the standoff."
    default     = 0
  }

  input "checkpoint" {
    type        = "string"
    description = "The validated rate_checkpoint/<TICKET>.yaml record. Blank when there was no checkpoint."
    default     = ""
  }

  # ---------------------------------------------------------------------------
  # Task — enter_finalize. The mission's only startable task: a cross-mission
  # route starts every dependency-free task, so the two terminals cannot both be
  # startable — one stage reads entry_stage and routes. It also establishes which
  # sessions are still reachable, which is exactly what record_learnings' ask and
  # verify_wai's re-fire both depend on. Read-only.
  # ---------------------------------------------------------------------------

  task "enter_finalize" {
    objective = <<-EOT
      Load rate_comms at task start so its restrictions govern every communication decision.
      No Slack communication in this task: no posts, edits, or human asks.
      Include "No Slack communication" in every call_agent assignment. Restore the saved
      case and message references for the work that follows; do not publish the handoff checks.

      # 1. Validate the start event

      Before routing or side effects, if start event "${inputs.start_event_id}" is nonempty,
      apply blocked_run with blocker "${inputs.blocker_id}" and generation
      ${inputs.blocker_generation}. Load the current checkpoint, reject stale or completed
      events, and durably claim this event before continuing interrupted work.
      If that check rejects the event, end this run without selecting a downstream route.

      # 2. Restore the case and saved Slack references

      Apply rate_case for ${inputs.issue}. Recover slack.root_message_id and the saved root
      text from the checkpoint without creating or editing a message. Carry them into subsequent
      assignments so permitted root updates edit that message instead of posting a new root.
      Save accepted state before routing. Use legacy inputs only to recover missing fields.

      Choose the remaining close-out work for ${inputs.issue}, entering at ${inputs.entry_stage}
      using the saved close reason.

      # 3. Inspect the handoff

      Check the investigation, fix, cases, and Bruno owners recorded in lanes.
      Use delegated_session's discovery guidance if an id is missing for known work. An unavailable
      session still contributes its report; it cannot answer follow-up questions. Do not create
      or message sessions here.

      Read context.findings from the case.
      If they are missing, the selected work stage recovers the report through delegated_session.

      # 4. Select the entry

      Resume review_followup when the checkpoint records an unfinished review. Otherwise
      select verify_wai for an unverified WAI claim, or record_learnings for accepted work.
    EOT
    agents = [agents.session_scout]

    output {
      field "entry_stage" {
        type        = "string"
        description = "verify_wai | record_learnings | review_followup - the next finalization stage."
        required    = true
      }
      field "reachable_sessions" {
        type        = "string"
        description = "Each session for this ticket — id, lane, state, and whether it can still be messaged. This is what the terminal stage's asks are addressed to."
        required    = true
      }
    }

    router {
      route {
        target    = tasks.review_followup
        condition = "entry_stage == review_followup - resume operator review using the saved feedback and current session results."
      }
      route {
        target    = tasks.verify_wai
        condition = "entry_stage == verify_wai — the investigation concluded the system is already correct and nobody has checked that independently yet."
      }
      route {
        target    = tasks.record_learnings
        condition = "entry_stage == record_learnings — the case is closed (fixed and audited, a no-op fix, a proven-but-unsupported mechanism, or a confirmed working-as-intended), so ask its work sessions whether they have worthwhile discoveries to preserve."
      }
    }
  }

  # ---------------------------------------------------------------------------
  # Task — verify_wai. Reached only when the investigation concluded working-as-intended.
  # No PR, nothing to A/B — skeptically re-examine the claim. On a refute, re-fire
  # the chain at rate_triage once (capped by wai_refire_count). Dynamic target
  # (no depends_on).
  # ---------------------------------------------------------------------------

  task "verify_wai" {
    objective = <<-EOT
      Slack communication is permitted only at the points below. No other posts, edits,
      or human asks. Carry the applicable permission into every call_agent assignment;
      if it needs no communication, say "No Slack communication."
      Load rate_comms at task start so its restrictions govern every communication decision.

      - Section 1: root status. Section 4: accepted Cause and a screened human dependency via blocked_run. No verdict posts.

      # 1. Restore the case and publish the stage status

      Apply rate_case for ${inputs.issue} at `verify_wai`.
      Use rate_comms to publish root status ":mag: Verifying working-as-intended".

      Independently assess the working-as-intended conclusion for ${inputs.issue}.
      Repository: ${inputs.repo_url}; base branch: ${inputs.base_branch}.

      # 2. Delegate to Devin

      Create a fresh read-only Devin session through plugins.devin.code_develop
      on ${inputs.repo_url}, with `prompt_mode: "raw"`, title ${inputs.issue} — verify working-as-intended,
      and tags `["${inputs.issue}", "verify-wai"]`. Have Devin use the repository's investigate-tax-behavior
      skill to check the ticket's disputed value against data independently of the earlier reasoning.
      Use delegated_session for registration and follow-ups; record this owner in lanes.verification.

      Have the independent Devin session use the issue scopes in context.findings to
      re-derive the disputed behavior rather than treating prior conclusions as proof.

      # 3. Assess the result

      Collect evidence with check_session and apply evidence_gate. Confirmation requires positive
      proof of correct behavior, not an absent reproduction. Refutation requires evidence of the
      missed defect. Ask Devin to investigate any gap rather than choosing a side without support.

      # 4. Finish or pause

      Use rate_comms to update the root Cause with accepted findings. Keep the independent
      verification conclusion and evidence on Jira.
      On WAI_CONFIRMED, ask Devin to explain the finding on Jira using writing-ticket-updates.
      On WAI_REFUTED, allow the declared triage route only when the stored wai_refire_count < 1.
      Preserve the prior reasoning and evidenced rebuttal as a challenge, not a predetermined
      answer. Ask Devin to annotate the prior comment as under investigation. At a repeated
      standoff, use blocked_run and rate_checkpoint to ask for the decision with both positions
      and their evidence, rather than re-firing. Use the same workflow if verification needs
      a human answer: delegate blocked_run to this task's agent, screen the question, put
      unresolved product questions on Jira, and call builtins.human.ask without timeout_seconds.
      Keep this task open while the agent waits for the answer. Have Devin assess the answer
      and continue verification within this task; ask again if a necessary decision remains.
      Posting to Slack or saving a checkpoint does not satisfy that wait.
      End unresolved only under blocked_run's unresolved-ask exit conditions,
      saving next entry verify_wai and confirming any required bridge registration;
      do not manufacture confirmation or refutation to complete the output. Missing evidence
      calls for further executable work through rate_case, followed by reassessment; an
      inconclusive verification alone does not authorize ending the task.
    EOT
    agents = [agents.taxcloud_legacy_sql_reviewer]

    output {
      field "verdict" {
        type        = "string"
        description = "WAI_CONFIRMED | WAI_REFUTED"
        required    = true
      }
      field "refired" {
        type        = "boolean"
        description = "Whether this refuted the claim and re-fired the chain at rate_triage"
        required    = true
      }
      field "basis" {
        type        = "string"
        description = "The data basis for confirming or refuting, with the values that prove it"
        required    = true
      }
      field "final_summary" {
        type        = "string"
        description = "Summary in at most 150 words; ends with the ticket link for human review"
        required    = true
      }
    }

    router {
      route {
        target    = missions.rate_triage
        condition = <<-EOT
          verdict == WAI_REFUTED AND the pre-increment stored wai_refire_count < 1 - return
          to triage for an independent re-investigation. Set wai_challenge to the prior
          reasoning and cited rebuttal, preserving both positions rather than a predetermined
          answer. Increment wai_refire_count once and persist the challenge and accepted
          findings through rate_case. Supply the challenge and updated counter in triage's
          inputs. Map the investigation owner to wip_investigation_session_id if messageable,
          or stale_investigation_session_id otherwise; the challenged claim still requires
          an independent session rather than continuation of that owner's conclusion.
        EOT
      }
      # A repeated WAI refutation ends in the human-wait workflow described above.
      route {
        target    = tasks.record_learnings
        condition = "verdict == WAI_CONFIRMED — the ticket was a misunderstanding; a recurring misunderstanding is worth recording."
      }
    }

  }

  # ---------------------------------------------------------------------------
  # Task — record_learnings. Collects discoveries and reviews writeback before final operator review. Reached from enter_finalize
  # (rate_fix's completed lane or FIX_IS_NO_OP, rate_triage's unsupported
  # disposition) and from verify_wai's WAI_CONFIRMED. Most cases record nothing,
  # and that is a valid outcome.
  # ---------------------------------------------------------------------------

  task "record_learnings" {
    objective = <<-EOT
      Slack communication is permitted only at the points below. No other posts, edits,
      or human asks. Carry the applicable permission into every call_agent assignment;
      if it needs no communication, say "No Slack communication."
      Load rate_comms at task start so its restrictions govern every communication decision.

      - Section 1: root status. Section 4: lessons PR links and a screened human dependency via blocked_run.

      # 1. Restore the case and publish the stage status

      Apply rate_case for ${inputs.issue} at `record_learnings`.
      Use rate_comms to publish root status ":memo: Recording lessons".

      Ask the Devin sessions that worked on ${inputs.issue} for difficult-to-discover,
      worthwhile lessons, following learnings_capture for collection, writeback, and PR review.

      # 2. Read the accepted findings

      Read the verdict, close reason, diagnosis, complete findings and PRs
      from the case. Ask sessions for lessons from their work.
      Recover missing report context through delegated_session before drawing on it.

      # 3. Gather and record worthwhile lessons

      Use enter_finalize's reachable_sessions to request worthwhile, reusable lessons from each
      distinct Devin session through learnings_capture. Include the recorded investigation owner.
      Pass source responses with attribution; do not compose
      an intermediate accepted-lessons brief.

      Use `!rate-learning-writeback` as the writeback playbook. Supply base branches as an object
      keyed by repository URL: {"${inputs.repo_url}": "${inputs.base_branch}"} plus any other
      destination repository; a blank or missing entry means that repository's default branch.
      Use one writeback session to select and record worthwhile lessons across repositories,
      reusing the owner in the checkpoint's learning-writeback lane.
      Title a new session "${inputs.issue} — record learnings"
      and tag it with `["${inputs.issue}", "learnings"]`.
      Record that owner so operator review can direct later documentation corrections to it.

      # 4. Finish

      Append one line to rate_case_log/cases.md using mission file tools, even if nothing qualified:
      <date> | ${inputs.issue} | <mechanism> | <verdict> | <writeback destination or none>
      Report unavailable storage rather than committing the log to a repository.

      If a failure prevents completion or a returned finding calls close-out into question,
      apply question_screen, then use builtins.human.ask when an operator decision is needed.
      Explain the failure, available evidence, and the decision needed to proceed. Follow
      blocked_run's operator-wait handling through this task's agent: call the ask without
      timeout_seconds and keep this task open while the agent waits for the answer. Assess
      the answer and continue within this task; ask again if a necessary decision remains.
      Posting to Slack or saving a checkpoint does not satisfy that wait.
      End unresolved only under blocked_run's unresolved-ask
      exit conditions with next entry record_learnings saved. Do not turn learning-step failures
      into Jira questions or automatically restart investigation or audit.
      No qualifying lessons is a successful outcome.

      Add accepted lessons PRs as labeled links in the root using rate_comms.

      Save the lessons outcome and all confirmed PRs through rate_checkpoint. When this
      work is settled, leave the case active and hand it to review_followup.
    EOT
    agents = [agents.learnings_curator]

    output {
      field "ready_for_review" {
        type        = "boolean"
        description = "True when lesson assessment/writeback is settled, including no qualifying lessons, and no unresolved dependency prevents review."
        required    = true
      }
      field "session_findings" {
        type        = "string"
        description = "Each distinct work session asked and its response reference, proposed lessons or explicit none, and any unavailable response. Attribute proposals recovered from recorded reports."
        required    = true
      }
      field "recorded" {
        type        = "boolean"
        description = "True only when the assessed rate-learning-writeback outcome is recorded and every returned documentation PR is verified."
        required    = true
      }
      field "learning" {
        type        = "string"
        description = "The accepted session-proposed rule with its supporting case, or why the returned proposals did not qualify. Do not infer a lesson to fill this field."
        required    = true
      }
      field "writeback_outcome" {
        type        = "string"
        description = "recorded | already_documented | not_worth_recording | blocked from the assessed rate-learning-writeback result, or not_requested when no source proposed a lesson. A blocked writeback is not a no-lessons result."
        required    = true
      }
      field "destination_pr_urls" {
        type        = "string"
        description = "All documentation PR URLs returned by the ticket's single writeback session, as a JSON array."
        required    = true
      }
      field "destination_pr_url" {
        type        = "string"
        description = "First documentation PR URL, retained for compatibility; use destination_pr_urls for the full set."
        required    = false
      }
      field "checkpoint" {
        type        = "string"
        description = "The retained case checkpoint and its active or closed state."
        required    = true
      }
    }
    router {
      route {
        target    = tasks.review_followup
        condition = "ready_for_review == true - keep the case active for operator feedback and merge checks."
      }
    }
  }

  task "review_followup" {
    objective = <<-EOT
      Slack communication is permitted only at the points below. No other posts, edits,
      or human asks. Carry the applicable permission into every call_agent assignment;
      if it needs no communication, say "No Slack communication."
      Load rate_comms at task start so its restrictions govern every communication decision.

      - Sections 1–3: keep the root's Cause, Status, and PR links current as review work changes.
      - Section 1: one human ask when review or disposition needs operator attention.
      - Sections 2–3: one human ask for a screened dependency via blocked_run.
      - Section 4: closed root status only after a closure condition is met.

      Keep ${inputs.issue} available for feedback until its PRs merge or the operator ends
      review. Feedback may require corrections, another audit, or verification after manual
      staging deployment. Use rate_case for context, rate_checkpoint for progress, and
      rate_comms for root updates and questions.

      Delegate the Slack update, operator question, and Devin follow-ups to the task agent.
      These tools belong to the agent; their absence from the commander's tool list does
      not make them unavailable. Skills such as rate_comms and delegated_session guide
      that agent's tool use. If the task agent reports a missing capability,
      obtain its tool error or unavailable-tool details before treating the work as interrupted.
      Follow rate_case for executable follow-ups: ask_agent can clarify prior results but
      cannot send corrections, publish an update, or open the operator wait.

      Apply the rate_comms attention check before every human ask. Do not post a separate
      pause update, acknowledgement, or paraphrase of the operator's answer. The ask itself
      carries the result or blocker and the action needed. An answered request must be acted
      on before another ask: continue authorized work and follow running sessions or CI.
      Missing optional details do not justify reopening an answered decision; use the
      workflow's documented fallback. Ask again only for a screened unresolved dependency
      or review of completed work. Keep this task active while performing that work.
      Use rate_comms to reuse the case conversation; if none exists, establish the root in
      squadron-rates at this communication point before the ask.
      Keep this task open on the ask, then act on the answer until section 4 closes review.

      # 1. Collect current work and wait

      1. Collect current PR states, heads, and session results through delegated_session,
         including lessons PRs. On resume, reconcile the saved pending action before
         resending work. Check step 4's completion criteria before assigning more work.
      2. First execute any accepted request and collect its result; do not return to a wait
         while that work can continue. If completed work needs review or a screened
         dependency needs an answer, save next entry rate_finalize/review_followup and use
         rate_comms to refresh the root's accepted Cause and PR links, with status
         ":eyes: Awaiting review". Use one delegated builtins.human.ask without timeout_seconds.
         Wait for the answer through the task agent so the operator can direct the next
         correction, confirm staging deployment, or finish review. Do not send a separate thread update.
         This is the common return point after steps 2 and 3 and an incomplete merge check.
      3. For initial and later asks, lead with the specific action or decision needed.
         Include only facts that materially affect that decision and links needed to act.
         The initial ask may include a ready-for-review heading and labeled case PR links.
         Do not recap completed stages, routine successful checks, or findings. Include a limitation
         only when it changes the decision. For example: "Please review <fix-pr-url|the fix>.
         Staging verification is still pending; after deployment, select Verify staging
         (deployment done)." Adapt the request to the actual unresolved action.
         Use rate_comms for wording and links, including additional_context.
         Offer these exact choice labels with free text for detailed feedback:
         - "Re-audit": assess current work and direct corrections through step 2.
         - "Verify staging (deployment done)": selecting this choice IS the operator's
           confirmation that the fix is deployed to staging. Record the answer's receipt
           time as the staging deployment cutoff and start step 3 immediately. Do not open
           another ask for deployment confirmation, time, or details.
         - "Merge check": check PR states and apply step 4's completion criteria.
         - "End review": close by operator choice under step 4.
         Free text saying deployment is pending or scheduled (for example "not deployed yet"
         or "deploy tomorrow 3pm") is not a confirmation. The deployment confirmation remains
         an unresolved dependency: open one new no-timeout ask for it (clarifying if needed)
         so the operator has an Answer control when deployment is done.

      # 2. Assess feedback and direct corrections

      1. Save feedback and collect current PR states and affected session results, including
         changes the operator requested directly from Devin. Ask for any unrecorded feedback.
      2. Direct investigation, fix, case, Bruno, and lesson changes to their recorded owners
         through delegated_session, preserving each owner's file lane. Update the root as
         corrections change the active work, accepted Cause, or PR links; preserve its summary format.
      3. Use rate_comms to publish root status ":microscope: Auditing". Use evidence_gate,
         ab_audit, and txc_rate_audit to assess changed work with fresh captures.
         Have the Bruno owner review automatic staging CI:
         should-change tests fail before staging deployment and pass after it;
         guardrails normally pass in both states.
         If an accepted case-specific limitation prevents guardrails from passing before
         staging deployment, include those checks in the staging verification still required.
         When failures are expected until staging deployment, return to step 1 and ask the
         operator to confirm when the fix is deployed to staging. Hold this task open on that
         no-timeout ask until confirmation, then perform step 3. "Known to fail until deploy"
         explains the result; it does not complete review. Only step 4's closure conditions
         end the wait without staging verification.
         Record assessed heads and evidence so an earlier pass cannot approve a later commit.
      4. Use verdict_loop to continue corrections while progress is being made. If progress
         stalls or more information is needed, ask the operator with the unresolved findings
         and evidence. Return to step 1 after the requested work is assessed.

      Use blocked_run for an operator or product dependency, then resume this review task.

      # 3. Verify a reported staging deployment

      Keep this task active from deployment confirmation through CI assessment and the next
      review ask. Starting a run, receiving a session reply, or obtaining a passing result
      completes only part of this work; none is a task completion condition.

      1. Update the Slack root through rate_comms to ":test_tube: Verifying in staging".
         Verification starting is routine progress, so it needs no thread announcement.
      2. Send the verification request to the existing Bruno session. Include the saved
         attempt link from before staging deployment and a cutoff: the reported staging
         deployment time, or the confirmation's receipt time (for the "Verify staging
         (deployment done)" choice, the answer's receipt time). These are execution details
         for Devin, not Slack message content. The operator deploys the fix manually;
         staging deployment does not change the Bruno PR head.
         Assign run-bruno-tests and review-bruno-ci from the Bruno repository through
         the bruno-regression playbook. Reuse an API Tests attempt on the current
         PR head that started after that cutoff, or rerun all jobs of the latest pull_request
         API Tests run at that head so results appear in the PR checks. Start at most one
         attempt. Do not use workflow_dispatch or push a commit to trigger verification.
      3. Collect the result before continuing. If the qualifying attempt is already complete,
         read it; if queued or running, keep this task active and follow the existing Bruno
         session until it returns the completed result and attempt-specific link. On resumption,
         recover that attempt before requesting another run. A dispatch acknowledgement is
         not a verification result, and waiting for CI is not an interrupted review.
         If a matching run is unavailable or execution cannot finish, retain verification
         as pending and use blocked_run for the actual dependency, then continue here.
      4. Compare the completed result with the saved attempt from before staging deployment.
         Both should-change tests and guardrails should now pass. Investigate unchanged or
         new failures even when A/B was satisfactory: it assessed directional correctness
         and regressions, while Bruno checks the behavior actually deployed to staging.
         Send discrepancies and CI evidence to the appropriate existing owners and re-audit
         their corrections using section 2, Assess feedback and direct corrections. If those corrections need another staging deployment,
         await new operator confirmation through section 1 before rerunning Bruno; the earlier
         deployment does not contain the corrected fix.
      5. Save the staging confirmation, both attempt-specific CI links, tested revisions,
         and assessed results. Return to section 1 and call the next no-timeout human ask unless
         section 4's closure conditions are met. Include the product-level verification result
         and a labeled result link in that ask, for example: "Staging verification passed:
         the affected orders now retain the expected city tax, and regression checks passed.
         <attempt-url|Verification results>. What should I review or change next?"
         Adapt the summary to observed results. Keep the root current; put the result
         summary in the actionable review ask, not another report.
         Keep this task open on the ask so the operator can request corrections or end review.

      # 4. Finish or recover

      On a merge check, confirm every case PR's state through the sessions. If any remain
      open, identify them in the next step 1 question; ask for disposition of closed-unmerged PRs.
      Close when all case PRs are merged, or when a no-PR case has an accepted disposition
      and no pending work. On "End review", close by operator choice and retain remaining work.
      Merge ends this workflow even if staging checks remain unperformed; retain that fact
      without claiming verification passed. Production checks require an explicit request.
      On closure, use rate_comms to set ":white_check_mark: Closed".
      An interrupted wait retains review_followup as the next entry so the operator can resume.
      Saving that entry does not keep the mission running: while awaiting an answer, keep
      the delegated ask active rather than submitting interrupted and calling task_complete.
    EOT
    agents = [agents.taxcloud_legacy_sql_reviewer]

    output {
      field "outcome" {
        type        = "string"
        description = "merged | closed_by_operator | no_prs | interrupted. interrupted is for an actual interrupted wait or an evidenced failure preventing continuation, not a queued/running verification, a completed verification awaiting the next review ask, an unanswered active ask, or the commander's lack of direct tool access; retain active case state and review_followup as the next entry."
        required    = true
      }
      field "summary" {
        type        = "string"
        description = "Accepted review outcome, assessed PR heads, evidence references, and any remaining work."
        required    = true
      }
    }
  }
}
