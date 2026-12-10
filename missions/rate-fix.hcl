mission "rate_fix" {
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

  # Second of the three rate missions: rate_triage -> rate_fix -> rate_finalize.
  # Everything that touches the repo lives here — the fix, the A/B cases, the
  # adversarial audit that grades them, and the Bruno suite that locks the
  # result in. It never decides whether there is a defect: rate_triage proved
  # that and persists the diagnosis in shared case memory.
  #
  # Entered only by route, never by a human: from rate_triage's assessment (a
  # proven defect), or from its discovery when a prior run blocked inside this
  # lane and the case resumes at the stage it stopped at.
  #
  # Routed graph (Squadron is acyclic — no backward edges):
  #   enter_fix   --router--> develop      (write the fix, or adopt a PR whose session died)
  #                      \--> author_tests (a live fix PR only lacks A/B coverage)
  #                      \--> audit        (fix and cases both exist; resume the judgment)
  #                      \--> bruno_tests  (the A/B is settled; only API coverage was outstanding)
  #   develop     --router--> author_tests (fix completed)
  #   author_tests --router--> audit       (coverage completed)
  #   audit       --router--> bruno_tests            (SATISFACTORY: lock the settled fix in)
  #                      \--> missions.rate_finalize (FIX_IS_NO_OP: the fix changes nothing)
  #   bruno_tests --router--> missions.rate_finalize
  #
  # The audit loop is why these four stages are one mission: the correction loop
  # runs audit <-> the Devin session that owns the work via send_message, and the
  # session ids that make it possible (fix, cases) are produced here. Splitting
  # audit out would hand it ids it cannot own.
  #
  # Task commanders assign work to the configured Squadron agent, assess its evidence,
  # and select routes. The agent coordinates Devin sessions using the named playbooks.
  # Repo mechanics live in txc-sqlserver-database's ratevariant-testing skill
  # (references/process.md), which the playbooks load.
  # Repository edits and database queries are Devin's; Squadron agents handle case coordination.
  #
  # Blocking on a human: the blocked_run skill, both ends. A stage that hits a
  # dependency first screens it and selects native ask-human for operator
  # decisions or a Jira question followed by an ask waiting for answers. Keep the
  # current task open on the ask, then assess the answer and continue within that task.
  # If the ask is cancelled or unavailable, blocked_run preserves the next stage
  # and handles recovery so a later run need not repeat finished work.
  memories = [memories.rate_checkpoint]

  # Cross-mission routes select the entry and supply accepted context; rate_case also retains
  # that context for continuation and recovery.

  agents = [
    agents.session_scout,
    agents.taxcloud_legacy_sql_implementer,
    agents.test_authoring_coordinator,
    agents.taxcloud_legacy_sql_reviewer
  ]

  # ---------------------------------------------------------------------------
  # Inputs — the typed handoff from rate_triage. This mission cannot read that
  # one's task outputs, so anything a stage here needs is declared: what is not
  # carried across does not exist.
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
    description = "Repo the fix lands in."
    default     = "https://github.com/FedTax/txc-sqlserver-database"
  }

  input "base_branch" {
    type        = "string"
    description = "Base branch the PR targets."
    default     = "main"
  }

  input "entry_stage" {
    type        = "string"
    description = "develop | author_tests | audit | bruno_tests — which stage this run starts at. develop on a normal proven defect (or to adopt a PR whose session is gone); author_tests when a live fix PR only lacks coverage; audit or bruno_tests only when resuming a run that blocked there with its state intact."
  }

  input "mechanism" {
    type        = "string"
    description = "The proven mechanism from rate_triage: what is wrong and where expected and actual part ways — the object(s)/symbol(s), the input that reaches them, and both values. Briefing material for the fix and the cases; not to be re-derived here."
    default     = ""
  }

  input "disposition" {
    type        = "string"
    description = "The remediation disposition rate_triage established: data/configuration change | procedure/function change | both. develop implements this and nothing wider."
    default     = ""
  }

  input "affected_roots" {
    type        = "string"
    description = "Procedures/functions the defect implicates, and for a data defect the tables/rows. A briefing hint and a cross-check on coverage — NOT the coverage checklist, which the ratevariant plan comment derives from the callgraph at the head SHA."
    default     = ""
  }

  input "evidence" {
    type        = "string"
    description = "The investigation's evidence chain: each load-bearing claim with its basis (measured|traced) and citation. What the fix is implemented against, and what audit anchors its predictions in."
    default     = ""
  }

  input "findings" {
    type        = "string"
    description = "Devin’s per-issue findings array as JSON. Recover from the accepted investigation report on resume."
    default     = ""
  }

  input "target_authority" {
    type        = "string"
    description = "Legacy resume input only. Preserve it with the prior report for Devin to convert into scoped findings; it is not a replacement for findings."
    default     = ""
  }

  input "production_evidence" {
    type        = "string"
    description = "The investigation's typed governed-production observations, including sufficient | insufficient | unavailable status and any ticket-visible gap outcome. Preserve this in every checkpoint; an empty list means production was not queried, not that production showed nothing."
    default     = "[]"
  }

  input "investigation_session_id" {
    type        = "string"
    description = "The session holding the investigation. Audit reaches back to it for an evidence question; blank when none survives."
    default     = ""
  }

  input "investigation_messageable" {
    type        = "bool"
    description = "Whether investigation_session_id can still be messaged. False means the verdict was carried forward from a terminated session, and the delegated_session rules for an unmessageable session apply — the evidence question goes to the cases session, which has the snapshot."
    default     = false
  }

  input "existing_pr" {
    type        = "string"
    description = "Existing fix PR URL carried from triage's existing_pr output or the checkpoint's artifacts.fix_pr.url. A known PR is adopted even if its branch or owner is not yet known. Blank means no existing PR was supplied."
    default     = ""
  }

  input "fix_pr_number" {
    type        = "number"
    description = "That PR's number, when existing_pr is set. 0 when unknown."
    default     = 0
  }

  input "fix_branch" {
    type        = "string"
    description = "That PR's head branch — every later session pushes to it. Blank when develop opens the PR."
    default     = ""
  }

  input "fix_session_id" {
    type        = "string"
    description = "The session that owns an existing fix PR and receives audit's corrections. Blank when develop will create the owner."
    default     = ""
  }

  input "fix_session_messageable" {
    type        = "bool"
    description = "Whether fix_session_id can still be messaged. False (or unknown) is why entry_stage is develop rather than author_tests on an existing PR: audit routes fixes to the owning session and cannot create one, so the lane needs a living owner first."
    default     = false
  }

  input "cases_session_id" {
    type        = "string"
    description = "The case-authoring session, when a prior run already produced one. Required to resume at audit or bruno_tests; blank otherwise."
    default     = ""
  }

  input "cases_mode" {
    type        = "string"
    description = "proc | data | both, from a prior run's case authoring. Tells a resumed audit which result comment to read. Blank when author_tests runs in this mission."
    default     = ""
  }

  input "checkpoint" {
    type        = "string"
    description = "The validated rate_checkpoint/<TICKET>.yaml record. Blank on a first pass through this lane, in which case the entry stage owes no blocked_run entry steps."
    default     = ""
  }

  # ---------------------------------------------------------------------------
  # Task — enter_fix. The mission's only startable task, and the only reason it
  # exists is that a cross-mission route starts every dependency-free task: four
  # entry points cannot all be startable, so one stage reads entry_stage and
  # routes. It is cheap and not pointless — it confirms the lane's sessions are
  # actually in the state the handoff claims before a stage commits to them.
  # Read-only: creates no session, sends no message.
  # ---------------------------------------------------------------------------

  task "enter_fix" {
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

      Confirm the state needed to enter ${inputs.entry_stage} for ${inputs.issue}.
      Repository: ${inputs.repo_url}; base branch: ${inputs.base_branch}.

      Read the diagnosis, complete findings, and cited evidence from the maintained case.

      # 3. Inspect the handoff

      Check the investigation, fix, and cases owners recorded in lanes.
      Compare reported ownership and resumability with the handoff. Do not create or message
      Devin sessions here.
      %{ if inputs.checkpoint != "" ~}
      This is a resumption. Use blocked_run's trigger-label entry step before routing; the work
      stage assesses new answers. Prior state:
      ${inputs.checkpoint}
      %{ endif ~}

      # 4. Select the entry

      Missing or empty findings require report recovery through delegated_session in the
      selected work stage before it acts on the requirement; preserve any legacy authority.
      Use the requested entry unless a writing lane needs an owner: a dead fix owner changes
      an author_tests/audit/bruno_tests entry to develop; a dead cases owner changes an
      audit/bruno_tests entry to author_tests. When both are dead, develop comes first because
      cases must cover the adopted fix. These stages adopt existing artifacts rather than recreate
      them. A missing investigation session alone does not prevent audit from asking other
      available Devin sessions for evidence.
    EOT
    agents = [agents.session_scout]

    output {
      field "entry_stage" {
        type        = "string"
        description = "develop | author_tests | audit | bruno_tests — the stage this run actually enters at, which is the input unless a dead session forced a correction: a dead fix session moves the entry to develop, a dead cases session to author_tests."
        required    = true
      }
      field "lane_state" {
        type        = "string"
        description = "Each carried session id with the state check_session reports and whether it can be messaged, plus whether the entry was corrected and why."
        required    = true
      }
      field "handoff_discrepancies" {
        type        = "string"
        description = "Anything the handoff claimed that the read contradicts — a session reported live that is terminated, a PR that is closed, a branch that is gone. Blank when it all lined up."
        required    = false
      }
    }

    router {
      route {
        target    = tasks.develop
        condition = "entry_stage == develop — no fix exists yet and this run writes it, or one exists whose owning session is gone and develop adopts it."
      }
      route {
        target    = tasks.author_tests
        condition = "entry_stage == author_tests — the fix PR exists with a live owner and what is missing is A/B coverage of it, either because no cases were ever written or because the session that wrote them is gone and this stage adopts them."
      }
      route {
        target    = tasks.audit
        condition = "entry_stage == audit — fix and cases both exist AND both sessions can still be messaged, so the run re-enters at the judgment rather than rebuilding what it is judging."
      }
      route {
        target    = tasks.bruno_tests
        condition = "entry_stage == bruno_tests — the A/B is settled and only the API regression coverage was outstanding, usually on an expected value a human had to supply."
      }
    }
  }

  # ---------------------------------------------------------------------------
  # Task — develop. Implementation only. The mission is only entered on a proven
  # defect, so it never has to decide whether there IS a defect. Dynamic target
  # (no depends_on); routes into author_tests only when the lane reports completed.
  # ---------------------------------------------------------------------------

  task "develop" {
    objective = <<-EOT
      Slack communication is permitted only at the points below. No other posts, edits,
      or human asks. Carry the applicable permission into every call_agent assignment;
      if it needs no communication, say "No Slack communication."
      Load rate_comms at task start so its restrictions govern every communication decision.

      - Section 1: root status. Section 4: PR links, accepted Cause, and a screened human dependency via blocked_run.

      # 1. Restore the case and publish the stage status

      Apply rate_case for ${inputs.issue} at `develop`.
      Use rate_comms to publish root status ":hammer: Fixing".

      Obtain a reviewable fix for ${inputs.issue} in ${inputs.repo_url} from the supplied diagnosis.

      # 2. Delegate to Devin

      Use delegated_session to resume the registered owner. When a new owner is needed, call
      plugins.devin.code_develop with !rate-fix in the task, `prompt_mode: "raw"`,
      and tags `["${inputs.issue}", "rate-fix"]`. Supply the case diagnosis, complete findings,
      cited evidence, and relevant unresolved gaps. Recover missing or empty findings
      through delegated_session before implementing a scoped change.

      Base branch: ${inputs.base_branch}
      Existing PR: `artifacts.fix_pr.url` from the case
      Fix branch: `artifacts.fix_pr.branch` from the case

      An existing PR is an adoption task, not a rewrite.
      If its branch is unknown, have Devin resolve it from that PR before making changes.

      # 3. Assess the result

      Collect Devin's result with check_session. Require a PR for completed work and investigate
      any reported contradiction with the diagnosis. Have Devin resolve missing support or
      contradictions in the affected finding before accepting completed work.
      A missed applicable path within the diagnosis goes back to the fix owner, not to a human
      asked whether inconsistent checkout, import, or filing behavior is acceptable.
      Require the fix owner’s impact_radius assessment and test recommendation from the actual
      diff, maintained in the PR’s Impact radius section. Accept it when the rationale supports
      the proposed coverage; otherwise ask the fix owner to resolve the specific gap.

      # 4. Finish or pause

      When the fix PR is ready, add its labeled link to the root's PR list using rate_comms.
      If findings need revision, have the investigation session assess them before changing
      the accepted Cause.

      Completed work proceeds to case authoring.
      For a blocking human dependency, apply question_screen and delegate blocked_run to
      this task's agent: put unresolved product questions on Jira, call builtins.human.ask
      without timeout_seconds. Keep this task open while the agent waits for the answer.
      Assess the answer with the owning Devin session and continue develop within this task;
      ask again if a necessary decision remains. Posting to Slack or saving a checkpoint
      does not satisfy that wait. Return needs_human only
      after blocked_run's unresolved-ask exit conditions, with next entry develop saved;
      confirm any required bridge registration before ending.
    EOT
    agents  = [agents.taxcloud_legacy_sql_implementer]

    output {
      field "outcome" {
        type        = "string"
        description = "completed | needs_human — needs_human only after the live ask ends unresolved and blocked_run fallback is recorded."
        required    = true
      }
      field "human_questions" {
        type        = "string"
        description = "The session's question-and-context pairs. Empty when outcome is completed."
        required    = true
      }
      field "pr_url" {
        type        = "string"
        description = "Full URL of the PR carrying the fix."
        required    = true
      }
      field "pr_number" {
        type        = "number"
        description = "PR number."
        required    = true
      }
      field "branch" {
        type        = "string"
        description = "Exact PR head branch. Every later session pushes to this branch."
        required    = true
      }
      field "applies" {
        type        = "boolean"
        description = "Whether the ratevariant label was applied to the PR (i.e. ratevariant will run)."
        required    = true
      }
      field "develop_session_id" {
        type        = "string"
        description = "Devin session id that owns the fix — the one it wrote, or the existing PR it adopted. author_tests forwards it as fix_session_id, and audit resumes it via send_message during the audit loop."
        required    = true
      }
      field "development_summary" {
        type        = "string"
        description = "What was changed, and where it diverges from the briefed diagnosis if it does."
        required    = true
      }
      field "impact_radius" {
        type        = "string"
        description = "Accepted fix-owner impact_radius assessment and test recommendation as JSON. Recover from the maintained PR Impact radius section when resuming an older report."
        required    = false
      }
      field "diagnosis_contradicted" {
        type        = "string"
        description = "Set when the code contradicted the briefed diagnosis: what the session found instead. Blank normally."
        required    = false
      }
      field "findings" {
        type        = "string"
        description = "Devin’s per-issue findings array, serialized as JSON and preserved unchanged from the accepted report; recover from that report on resume."
        required    = false
      }
    }

    router {
      route {
        target    = tasks.author_tests
        condition = "outcome == completed"
      }
      # `needs_human` has no route; emit it only after the live ask ends unresolved and fallback is recorded.
    }
  }

  # ---------------------------------------------------------------------------
  # Task — author_tests. Reached only on the applies path, so it always has real
  # work (no self-skip). Authors the ratevariant cases/alteration, then hands off
  # to audit. Dynamic target (no depends_on); routes into audit only when the lane reports
  # completed.
  # ---------------------------------------------------------------------------

  task "author_tests" {
    objective = <<-EOT
      Slack communication is permitted only at the points below. No other posts, edits,
      or human asks. Carry the applicable permission into every call_agent assignment;
      if it needs no communication, say "No Slack communication."
      Load rate_comms at task start so its restrictions govern every communication decision.

      - Section 1: root status. Section 4: PR links and a screened human dependency via blocked_run.

      # 1. Restore the case and publish the stage status

      Apply rate_case for ${inputs.issue} at `author_tests`.
      Use rate_comms to publish root status ":test_tube: Testing".

      Obtain ratevariant coverage for ${inputs.issue} on the existing fix branch.

      # 2. Delegate to Devin

      Read the fix PR/branch from artifacts and resume the cases owner in lanes through
      delegated_session. If a replacement is needed, call
      plugins.devin.code_develop on ${inputs.repo_url}, with !ratevariant-cases in the task,
      `prompt_mode: "raw"`, and tags `["${inputs.issue}", "rate-cases"]`. Ask it to adopt existing cases.

      Supply the PR, prior coverage, outstanding questions, and the stored diagnosis.

      Devin selects situations and investigates fixtures using the playbook. Case YAML describes
      inputs, not expected outputs.

      Supply the latest accepted findings, using delegated_session for report recovery.

      # 3. Assess the result

      Collect the result with check_session. Require offline validation and coverage or an
      evidenced gap for each affected root. Ask Devin to investigate missing support rather than
      inventing a fixture yourself. Case authoring preserves the accepted per-issue requirements.

      # 4. Finish or pause

      Keep the root's PR links current using rate_comms.

      Completed coverage proceeds to audit, including justified limits for the auditor to assess.
      For a blocking human dependency, apply question_screen and delegate blocked_run to
      this task's agent: put unresolved product questions on Jira, call builtins.human.ask
      without timeout_seconds. Keep this task open while the agent waits for the answer.
      Assess the answer with the owning Devin session and continue author_tests within this task;
      ask again if a necessary decision remains. Posting to Slack or saving a checkpoint
      does not satisfy that wait. Return needs_human only
      after blocked_run's unresolved-ask exit conditions, with next entry author_tests saved;
      confirm any required bridge registration before ending.
    EOT
    agents  = [agents.test_authoring_coordinator]

    output {
      field "outcome" {
        type        = "string"
        description = "completed | needs_human — needs_human only after the live ask ends unresolved and blocked_run fallback is recorded."
        required    = true
      }
      field "human_questions" {
        type        = "string"
        description = "The session's question-and-context pairs. Empty when outcome is completed."
        required    = true
      }
      field "mode" {
        type        = "string"
        description = "proc | data | both"
        required    = true
      }
      field "cases_session_id" {
        type        = "string"
        description = "Devin session id from the case-authoring run, resumed via send_message in the audit phase to augment cases/probes"
        required    = true
      }
      field "fix_session_id" {
        type        = "string"
        description = "The session that owns the fix and receives audit's corrections: develop's when develop ran, otherwise the live session carried in as the fix_session_id input."
        required    = true
      }
      field "coverage_gaps" {
        type        = "string"
        description = "Roots/paths not coverable on the reporting merchant, with reasons (including reasons Devin gives)"
        required    = false
      }
      field "findings" {
        type        = "string"
        description = "Copy findings unchanged from develop, or recover the accepted report on resumption. Case authoring does not revise investigation findings."
        required    = false
      }
    }

    router {
      route {
        target    = tasks.audit
        condition = "outcome == completed"
      }
      # `needs_human` has no route; emit it only after the live ask ends unresolved and fallback is recorded.
    }
  }

  # ---------------------------------------------------------------------------
  # Task — audit. Pure A/B. Reached only from author_tests (send_to). Runs the
  # ratevariant A/B, interrogates the captures, and loops precise fixes into the
  # sessions that own them. The audit method lives in the ab_audit /
  # txc_rate_audit / evidence_gate / verdict_loop skills the agent composes —
  # this objective is only this case's parameters. Dynamic target (no
  # depends_on); routes to bruno_tests on SATISFACTORY.
  # ---------------------------------------------------------------------------

  task "audit" {
    objective = <<-EOT
      Slack communication is permitted only at the points below. No other posts, edits,
      or human asks. Carry the applicable permission into every call_agent assignment;
      if it needs no communication, say "No Slack communication."
      Load rate_comms at task start so its restrictions govern every communication decision.

      - Section 1: root status. Section 4: a screened human dependency via blocked_run. No audit-report posts.

      # 1. Restore the case and publish the stage status

      Apply rate_case for ${inputs.issue} at `audit`.
      Use rate_comms to publish root status ":microscope: Auditing".

      Judge the ratevariant evidence for ${inputs.issue} and coordinate evidenced corrections.

      # 2. Work with Devin

      Read the fix PR, cases mode, and lane owners from the case. Check available sessions
      and use send_message/check_session for bounded evidence requests.
      Do not use code_qa. A missing investigation owner is not a reason to stop: ask an available
      Devin session with relevant context to investigate. Evidence gathering does not change its
      file ownership, and you retain acceptance of the result.

      Use txc_rate_audit to assess the fix owner’s maintained Impact radius section and
      impact_radius report, accepting or rejecting its test recommendation. Recover an older
      report’s missing assessment from the fix owner. Request predictions, captures, and
      technical analysis for the accepted coverage. Delegate the workflow trigger using the
      repository’s ratevariant-testing dispatch instructions.
      Route code corrections to the fix owner and case corrections to the cases owner.
      When a correction changes the assessed impact, have the fix owner update its assessment
      and recommendation. If a migration changes, have the cases owner update its alteration
      too. Use session_lane when a request includes editing shared PR content.

      Supply the latest accepted findings, using delegated_session for report recovery.

      # 3. Assess the evidence

      Apply evidence_gate, ab_audit, and txc_rate_audit. Obtain predictions before examining results.
      Assess captures for the required modes using the run details in the automatic GitHub
      result comment. A successful plan, a diff, an absent diff, or an author's assurance is
      not enough to pass.

      CASES_INADEQUATE calls for an evidenced coverage correction; FIX_OR_TICKET_WRONG calls for
      an implementation correction. Keep expected-output analysis outside case YAML. A
      SATISFACTORY result requires support for the implemented findings' treatment and dates;
      a passing A/B does not supply missing support. Have Devin resolve gaps in the affected
      finding before accepting that result. FIX_IS_NO_OP requires positive evidence of correct prior behavior
      or a dead changed branch, not just failure to reproduce.

      # 4. Finish or pause

      Use verdict_loop: continue while making progress; ask the operator when progress
      stalls or more information is needed. Preserve the supported verdict. On FIX_IS_NO_OP, ask Devin to verify
      read-only, post the product-level finding using writing-ticket-updates, and add a PR note;
      do not close or revert the PR. Stop further case work.

      On CASES_INADEQUATE or FIX_OR_TICKET_WRONG, keep this task open and have the reviewer
      obtain corrections from the owning Devin session, then reassess the evidence. These
      verdicts prevent downstream routing while corrections remain unresolved. Use rate_case
      to assign further executable work; identifying the correction does not complete it.
      When a human decision is required, apply blocked_run through the reviewer: screen the
      question, use Jira for an unresolved product question, and call builtins.human.ask
      without timeout_seconds.
      Keep this task open while the agent waits for the answer. Assess it and continue
      the audit/correction loop within this task; ask again if a necessary decision remains.
      End unresolved only under blocked_run's unresolved-ask exit conditions, saving next
      entry audit and confirming any required bridge registration. Posting to Slack or saving
      a checkpoint does not satisfy the wait. A coverage limit alone does not warrant a Jira question.
    EOT
    agents = [agents.taxcloud_legacy_sql_reviewer]

    output {
      field "findings" {
        type        = "string"
        description = "Latest accepted per-issue findings as JSON, preserved from Devin's report for downstream work."
        required    = false
      }

      field "verdict" {
        type        = "string"
        description = "SATISFACTORY | FIX_IS_NO_OP | CASES_INADEQUATE | FIX_OR_TICKET_WRONG at exit. These four are the whole vocabulary; the investigation's DEFECT_PROVEN / WORKING_AS_INTENDED belong to another stage and mean something else."
        required    = true
      }
      field "iterations" {
        type        = "number"
        description = "Run + audit iterations completed"
        required    = true
      }
      field "working_as_designed" {
        type        = "boolean"
        description = "True only when the accepted verdict is FIX_IS_NO_OP. This describes the finding; it does not authorize reverting code."
        required    = true
      }
      field "confirmed_findings" {
        type        = "string"
        description = "Accepted findings with supporting case captures, PR head, and plan/run references. Include the accepted state/TIC criteria or explicit full-suite decision and scope rationale for downstream Bruno coverage. Include bugs, reachability, value discrepancies, blast radius, and path inconsistencies where applicable."
        required    = true
      }
      field "open_questions" {
        type        = "string"
        description = "Unresolved questions and coverage gaps associated with the affected finding, including the evidence checked and what remains needed."
        required    = false
      }
      field "final_summary" {
        type        = "string"
        description = "At most 150 words: accepted result, what changed during audit, and any stall or unresolved gap. Include a no-op Jira comment reference when posted; end with the fix PR URL."
        required    = true
      }
    }

    router {
      route {
        target    = tasks.bruno_tests
        condition = "verdict == SATISFACTORY — the fix is settled and correct, so author the Bruno regression suite."
      }
      route {
        target    = missions.rate_finalize
        condition = <<-EOT
          verdict == FIX_IS_NO_OP — skip Bruno and enter record_learnings.
          Set close_reason = 'audit FIX_IS_NO_OP' and use this audit's verdict. Map
          confirmed_findings to audit_findings; include its citations alongside the investigation
          evidence, with each conclusion attributed. Carry complete findings unchanged.
          Preserve the latest artifacts, Devin session owners, and open questions from completed
          work or resumed state through rate_case and populate the destination inputs.
          Map existing_pr to fix_pr_url when develop did not run.
        EOT
      }
      # Correction verdicts remain in the audit task. An unresolved exit requires
      # blocked_run's exit conditions and saved continuation; neither verdict routes onward.
    }

  }

  # ---------------------------------------------------------------------------
  # Task — bruno_tests. Reached only on audit's SATISFACTORY verdict, so the
  # red/green API tests are written against a settled, correct fix — never one
  # still looping. Dynamic target (no depends_on); hands the accepted work to
  # rate_finalize.
  # ---------------------------------------------------------------------------

  task "bruno_tests" {
    objective = <<-EOT
      Slack communication is permitted only at the points below. No other posts, edits,
      or human asks. Carry the applicable permission into every call_agent assignment;
      if it needs no communication, say "No Slack communication."
      Load rate_comms at task start so its restrictions govern every communication decision.

      - Section 1: root status. Section 4: PR links and a screened human dependency via blocked_run.

      # 1. Restore the case and publish the stage status

      Apply rate_case for ${inputs.issue} at `bruno_tests`.
      Use rate_comms to publish root status ":writing_hand: Authoring Bruno tests".

      Obtain API regression coverage for ${inputs.issue} after a SATISFACTORY audit.

      # 2. Delegate to Devin

      Read the fix PR and branch from artifacts.fix_pr.
      Resume the checkpoint's Bruno owner through delegated_session. When a new owner is needed,
      call plugins.devin.code_develop with repo_url
      https://github.com/FedTax/txc-bruno, !bruno-regression in the task, `prompt_mode: "raw"`,
      and tags `["${inputs.issue}", "bruno"]`. Ensure Devin can read the SQL repository skills too.

      Supply the ticket, PR, accepted audit results, investigation findings, and open questions.
      Explicitly include the accepted state/TIC criteria or full-suite decision and rationale
      from audit.confirmed_findings (context.audit_findings on resume). If absent, recover
      the decision from the audit evidence before briefing Bruno; missing scope is not an
      accepted full-suite decision.
      Assign author-bruno-tests and review-bruno-ci from the Bruno repository through
      !bruno-regression. Supply the established scenario expectations and deployment
      state for review. CI runs the tests in staging; authoring does not independently
      execute API requests.

      Supply the latest accepted findings, using delegated_session for report recovery.

      # 3. Assess the result

      Collect Devin's result with check_session. Require cited authority for assertions and an
      explicit reason for unwritten scenarios. Assess CI results against deployment state:
      should-change tests fail before deployment and pass afterward; guardrails pass in both.
      Expected pre-deployment failures demonstrate the regression and allow this stage to finish.
      Save the assessed attempt-specific CI link in the case record as the pre-deployment
      baseline; a run-level link changes its displayed result when CI is rerun.
      Send unexpected results to the owning sessions for assessment and correction.

      # 4. Finish or pause

      Add the Bruno PR's labeled link to the root using rate_comms.

      Completed work proceeds to finalization. Continue technical corrections while making
      progress. If progress stalls or more information is needed, ask the operator with
      the remaining failures and evidence.
      For a blocking human dependency, apply question_screen and delegate blocked_run to
      this task's agent: put unresolved product questions on Jira, call builtins.human.ask
      without timeout_seconds. Keep this task open while the agent waits for the answer.
      Assess the answer with the owning Devin session and continue bruno_tests within this task;
      ask again if a necessary decision remains. Posting to Slack or saving a checkpoint
      does not satisfy that wait. Return needs_human only
      after blocked_run's unresolved-ask exit conditions, with next entry bruno_tests saved;
      confirm any required bridge registration before ending.
    EOT
    agents  = [agents.test_authoring_coordinator]

    output {
      field "findings" {
        type        = "string"
        description = "Latest accepted per-issue findings as JSON, preserved from Devin's report for downstream work."
        required    = false
      }

      field "outcome" {
        type        = "string"
        description = "completed | failed | needs_human - completed means authored tests and reviewed CI results match deployment state; expected pre-deployment failures are successful completion. needs_human requires an ended unresolved ask and recorded blocked_run fallback."
        required    = true
      }
      field "human_questions" {
        type        = "string"
        description = "The session's question-and-context pairs. Empty when outcome is completed."
        required    = true
      }
      field "bruno_session_id" {
        type        = "string"
        description = "Devin session id that authored the regressions and reviewed CI results"
        required    = true
      }
      field "bruno_pr_url" {
        type        = "string"
        description = "URL of the txc-bruno PR with the authored regression tests"
        required    = true
      }
      field "validation" {
        type        = "string"
        description = "Bruno CI results as JSON: staging deployment state, should-change results, guardrail results, and evidence reference."
        required    = true
      }
      field "scenarios" {
        type        = "string"
        description = "The scenarios the Bruno suite locks in (should-change + guardrails), each with the authority its expected value traces to"
        required    = true
      }
      field "unwritten_scenarios" {
        type        = "string"
        description = "Scenarios not authored, with what each would need: no authoritative expected value, a merchant other than the fixed 20, or a v1-only surface the suite cannot reach"
        required    = false
      }
    }

    router {
      route {
        target    = missions.rate_finalize
        condition = <<-EOT
          outcome == completed — enter record_learnings with close_reason = 'fix audited
          SATISFACTORY and Bruno CI results match deployment state' and verdict = SATISFACTORY.
          Use the latest accepted outputs or resumed state. Map audit.confirmed_findings to
          audit_findings and retain its citations alongside the investigation evidence.
          Carry complete findings unchanged. Combine audit.open_questions and this task's
          unwritten_scenarios into open_questions, preserving which are deliberate coverage
          limits rather than human blockers. Save the current PRs, CI results, and Devin
          session owners through rate_case and populate the destination inputs; map
          existing_pr to fix_pr_url when develop did not run.
        EOT
      }
      # Failed or blocked work retains bruno_tests as its next entry; expected pre-deployment failures allow completion.
    }
  }
}
