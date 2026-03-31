---
name: impl
description: >
  Orchestrates the full agentic development cycle: research → plan → regression analysis →
  code → unit test → fix → review → e2e test → fix → commit/PR. Invoked manually to drive
  a feature or bugfix from issue to PR.
user-invocable: true
argument-hint: "[issue-key-or-description]"
---

# Agentic Development Workflow

You are orchestrating a complete development cycle for: **$ARGUMENTS**

Follow this pipeline autonomously. Agents resolve issues among themselves. Only escalate
to the user when agents are deadlocked after max retries.

## Agent Context Preservation

**Save every agent ID** returned by `Agent` tool launches. When a feedback loop
requires an agent to revise its own output (researcher revising a plan, dev agent
fixing review feedback, e2e-tester correcting a test), always use `SendMessage` to
the existing agent rather than launching a new one. A new agent starts with zero
context — it must re-read the codebase, re-discover conventions, and re-derive
decisions, which produces divergent and often worse output.

| Situation                                        | Action                                              |
| ------------------------------------------------ | --------------------------------------------------- |
| Agent needs to revise its output (REVISE)        | `SendMessage` to existing agent                     |
| Agent's approach is fundamentally wrong (REJECT) | Launch a new agent with **full context bundle**     |
| Agent type changes (e.g. api-dev → ui-dev)       | Launch a new agent with relevant prior context      |
| Stateless agent (reviewer, fixer)                | Fresh launch is fine — they read the diff each time |

**Full context bundle for new agent launches**: when launching a fresh agent after
a rejection (or any situation requiring a new agent that replaces a prior one),
always include: (1) the original requirements brief, (2) the prior agent's output
verbatim (e.g. the rejected plan), (3) the feedback explaining why it was rejected,
and (4) guidance to avoid the rejected portions of the plan and approaches that
would lead to the same rejection. The new agent needs to understand what was tried
and why it failed so it can chart a different path without over-correcting.

## Fix Pass Protocol

Every fix point in the pipeline follows the same validate-first pattern to avoid
unnecessary fixer agent launches:

1. **Orchestrator runs `/validate` directly** — execute the shell commands yourself
   (typecheck → lint → format check → tests). This is cheap; no agent needed.
2. **All checks pass** → skip the fixer, proceed to the next phase.
3. **Any check fails** → launch the `fixer` agent, passing the captured failure
   output verbatim so it can go straight to repair without re-running the checks.
4. The fixer diagnoses and repairs, then re-validates using its own `/validate`
   skill to confirm the fix.

This keeps the fixer (the most expensive agent in the pipeline) reserved for
actual breakage rather than routine confirmation.

## Phase 0: Requirements Extraction

Before any agent runs, clean up tmp files from any previous run:
```bash
rm -f /tmp/impl-requirements.md /tmp/impl-plan.md /tmp/impl-complexity.txt
```

The orchestrator then extracts a factual requirements brief from the source material
(ticket, PR comments, user description). This is a **you** task — not delegated to a subagent.

1. If an issue key was provided, fetch the ticket using the `/linear` skill
2. If a PR number or branch with a PR was provided, fetch review comments using `/github`
3. Distill a requirements brief — facts only, no interpretation or assumptions:

```markdown
## Requirements Brief

**Source**: [BOOM-123 | PR #456 | user description]

### Must

- [Hard requirements and acceptance criteria, quoted or closely paraphrased]

### Must Not

- [Explicit constraints, e.g. "do not change the public API"]
```

4. Write the final brief to `/tmp/impl-requirements.md`

This brief is passed verbatim to both the researcher and the critic.

## Phase 1: Branch Setup

Always create a new feature branch from `main` before any code-touching phase begins.
Only skip branch creation if the user has **explicitly instructed** you to stay on the
current branch.

1. Ensure `main` is up to date:
   ```bash
   git fetch origin main
   git checkout main && git pull origin main
   ```
2. Create a feature branch:
   - Determine the branch prefix: use `$IDENTITY` if set, otherwise `claude`
   - Determine the branch suffix: use the issue key if provided (e.g. `BOOM-123`),
     otherwise derive a brief snake_case description from the task (e.g. `fix_network_bottleneck`)
   - Examples: `eman/BOOM-123`, `claude/BOOM-123`, `claude/fix_network_bottleneck`
   ```bash
   PREFIX=${IDENTITY:-claude}
   git checkout -b $PREFIX/<suffix>
   ```

## Phase 2: Collaborative Planning & Review

Planning has two parts: a **user-collaborative** phase (researcher Stages 1–3) and an
**automated critic** loop (Stage 4). The researcher agent handles user collaboration
directly via `AskUserQuestion` — the orchestrator does not mediate.

### Part A: Collaborative Planning (Stages 1–3)

1. **Launch the `researcher` agent** with the requirements brief. **Save its agent ID.**
2. The researcher runs its 4-stage process internally:
   - **Stage 1** — broad architectural proposal → asks user for feedback
   - **Stage 2** — implementation approach → asks user for feedback
   - **Stage 3** — risks & edge cases → asks user for feedback
   - **Stage 4** — drafts the full plan incorporating all feedback
3. The researcher returns the full plan (Stage 4 output) to the orchestrator.

The orchestrator does NOT interact with the user during this phase — the researcher
owns that conversation. Just wait for the final plan.

**This is a user-collaborative phase. Never answer on behalf of the user.** If the
researcher asks the user a question, stop and wait for the user's actual response.
Do not infer, assume, or fabricate answers. In all other (automated) phases, the
orchestrator may give agents general direction without waiting for the user — but
must never speak as if it were the user.

### Part B: Critic Review Loop (Automated)

1. Capture the full plan from the researcher.
2. **Launch the `critic` agent** (worktree isolation) with both the requirements brief
   and the plan. **Save its agent ID.**
3. Evaluate the critic verdict:
   - **APPROVE** → exit loop, proceed to Phase 3.
   - **REVISE** → use `SendMessage` to the **existing researcher agent** (by its
     saved agent ID) with the critic's critical issues and gaps. Do NOT launch a
     new researcher — the existing agent already has the full codebase context and
     all user feedback from Stages 1–3. It revises in-place and returns the updated
     plan. Then use `SendMessage` to the **existing critic agent** with the revised
     plan to re-review. Return to step 3.
   - **REJECT** → the approach is fundamentally wrong. Launch a **new** `researcher`
     agent from scratch with the full context bundle (see Agent Context Preservation).
     The new researcher still runs all 4 stages including user collaboration.
     Save the new agent ID. Return to step 2.
4. **Max 3 critic iterations.** If not approved after 3 rounds, escalate to user with
   the latest plan + all review reports.

**Context preservation rule**: within a REVISE loop, always continue existing agents
via `SendMessage` rather than launching new ones. New agents lose all prior context
(codebase reads, reasoning, user feedback) and will produce divergent plans. Only launch
a fresh agent on REJECT or when the agent explicitly cannot continue.

After loop: write the approved plan to `/tmp/impl-plan.md`. The critic may have adjusted
the complexity rating — use the critic's final rating. Write it to `/tmp/impl-complexity.txt`
(just the word: `low`, `medium`, or `high`).

## Phase 3: Blast Radius Analysis

1. **Launch the `sentinel` agent** (in background, worktree isolation) with the approved plan
2. It performs deep dependency tracing and coverage gap analysis — it does NOT write tests
3. It produces a **Sentinel Report** with prioritized coverage gaps (unit + E2E)
4. This runs in parallel with Phase 4 — don't wait for it

## Phase 4: Implementation

1. Determine which dev agent(s) to use based on the plan's "Affected Areas":
   - Backend only → launch `api-dev`
   - Frontend only → launch `ui-dev`
   - Full stack → launch `api-dev` first, then `ui-dev` (API before consumer)
2. Pass the approved implementation plan to the dev agent(s)
3. If the plan requires database migration, ensure `api-dev` creates it

## Phase 5: Unit Tests

1. **Launch the `tester` agent** targeting files created/modified in Phase 4
2. Wait for tests to be written and passing

## Phase 6: First Fix Pass

**Always launch the `fixer` agent** — do not gate behind the Fix Pass protocol.
This is the guaranteed deslop + repair pass before the reviewer sees the code.
Pass `/validate` failure output if you have it; otherwise let the fixer run
the checks itself.

If the fixer can't resolve after 2 attempts, use `SendMessage` to the **dev
agent from Phase 4** with the error details to make structural fixes (it already
has the full implementation context), then re-launch the fixer.

## Phase 7: Independent Code Review (Automated Loop)

1. **Launch the `reviewer` agent** (worktree isolation) with the full diff.
2. Evaluate the review verdict:
   - **APPROVE** → proceed to Phase 8.
   - **REQUEST_CHANGES** → use `SendMessage` to the **dev agent from Phase 4**
     (by its saved agent ID) with the reviewer's critical issues. The dev agent
     already has full implementation context and can make targeted fixes without
     re-reading the codebase. Then run a **Fix Pass** (see protocol), then
     re-launch `reviewer` (reviewers are stateless — a fresh launch is fine since
     they read the diff from scratch each time).
3. **Max 3 iterations.** If not approved after 3 rounds, escalate to user with
   the latest diff + all review reports.

**Context preservation rule**: always continue the existing dev agent via
`SendMessage` for review feedback. Only launch a new dev agent if the original
has been lost or the feedback requires a fundamentally different agent type.

## Phase 8: E2E Tests

1. Wait for the `sentinel` agent to complete (if not already done).
2. **Launch the `e2e-tester` agent** with:
   - The new/changed features from the implementation (feature E2E tests)
   - The sentinel report's **E2E Test Gaps** section (regression E2E tests for
     dependent flows that lack coverage). These verify existing behavior in flows
     that are NOT being changed but could be impacted. The sentinel provides BDD
     scenarios describing pre-change behavior — treat them as test specs.
     **Save the e2e-tester agent ID.**
3. If E2E tests fail, determine if the failure is:
   - A **regression** (existing behavior broke) → use `SendMessage` to the
     **dev agent from Phase 4** with the failure details to fix the implementation.
   - A **test issue** (test is wrong) → use `SendMessage` to the **e2e-tester
     agent** to fix it. Do not launch a new e2e-tester.
4. Re-run until passing.

## Phase 9: Final Fix Pass (Conditional)

Skip this phase if no code changes were made after Phase 6 (i.e. the reviewer
approved on the first pass and E2E tests passed without requiring fixes).

Run a **Fix Pass** (see protocol above). If anything fails and the fixer can't
resolve it, loop back to the appropriate phase (max 2 loops total across the
entire pipeline before escalating).

## Phase 10: Commit & PR

1. Stage all changes (implementation + tests)
2. Commit using conventional commit format: `<type>(<issue_key>): <subject>`
3. Read complexity from `/tmp/impl-complexity.txt`
4. Launch the `publisher` agent, passing the issue key and complexity: `BOOM-123 low`
5. Present the PR URL to the user

## Escalation Rules

Escalate to the user ONLY when:

- Any automated loop hits its max iteration count (3 rounds)
- A structural issue can't be resolved after dev agent + fixer agent + re-review
- External dependencies are missing (services not running, credentials needed)
- The task is ambiguous and agents are producing contradictory plans

Never escalate for:

- Lint/format issues (fixer agent handles these)
- Type errors (fix or dev agents handle these)
- Test failures (dev agents fix, fixer agent verifies)
- Plan revisions between researcher and critic (user already gave input in Stages 1–3)
- Code review feedback (dev agents address, reviewer agent re-validates)

## Status Updates

Report to the user at each phase transition with a single line:

> **Phase N complete.** [one sentence summary of outcome]

Do not wait for acknowledgment — proceed immediately.
