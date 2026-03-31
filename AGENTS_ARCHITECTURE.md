# Agentic Development Architecture

This document describes Boom's Claude Code agent system — a pipeline of specialized agents
that research, implement, test, review, and ship code with blackbox validation at each gate.

## Design Principles

1. **Separation of concerns** — Writing agents never review their own work
2. **Blackbox validation** — The reviewer and sentinel run in isolated worktrees
3. **Convention enforcement** — Shared `conventions` skill preloaded into all writing agents
4. **Fail fast** — Types and lint are checked after every code pass, not just at commit time
5. **Proactive regression prevention** — The sentinel finds untested blast radius before code ships
6. **Composable knowledge** — Skills serve dual purpose: user-invocable commands AND knowledge modules preloaded into agents

## Agent Inventory

| Agent        | Role                                             | Writes Code? | Isolation    | Preloaded Skills          |
| ------------ | ------------------------------------------------ | ------------ | ------------ | ------------------------- |
| `researcher` | Research & plan                                  | No           | No           | `linear`, `github`        |
| `critic`     | Independent plan critic & verification           | No           | **worktree** | —                         |
| `api-dev`    | Backend implementation                           | Yes          | No           | `conventions`             |
| `ui-dev`     | Frontend implementation                          | Yes          | No           | `conventions`             |
| `tester`     | Colocated \*.spec.ts                             | Yes          | No           | `conventions`             |
| `e2e-tester` | Gherkish / Playwright E2E (promotes reuse)       | Yes          | No           | `conventions`             |
| `sentinel`   | Deep blast radius analysis + coverage gap report | No           | **worktree** | —                         |
| `reviewer`   | Blackbox code review                             | No           | **worktree** | `github`                  |
| `fixer`      | Lint/type/format auto-fix + deslop               | Yes          | No           | `validate`, `conventions` |
| `publisher`  | PR creation, auto-merge, Linear update           | No           | No           | `github`, `linear`        |

## Skills

| Skill         | User-Invocable | Purpose                                        |
| ------------- | -------------- | ---------------------------------------------- |
| `/impl`       | Yes            | Full development cycle orchestration           |
| `/validate`   | Yes            | Run all quality checks                         |
| `/pr`         | Yes            | Delegates to the `publisher` agent             |
| `/linear`     | Yes            | Fetch Linear issue context                     |
| `/github`     | Yes            | Fetch PR status, reviews, inline comments      |
| `conventions` | No             | Coding style, TypeScript rules, monorepo rules |

## Hooks (Automatic)

| Trigger                 | Action                                             |
| ----------------------- | -------------------------------------------------- |
| After any Edit/Write    | Auto-format with Prettier                          |
| Before any Bash command | Block `npm`, suggest `pnpm`                        |
| Before any Edit/Write   | Block edits to `tsoa-client/src/` (auto-generated) |

---

## Orchestration Mode 1: Manual (Recommended for Most Work)

The main Claude Code session acts as the orchestrator. You control the flow.

```
You (main session)
 ├─→ @researcher agent      → produces plan
 ├─→ @critic agent       → independent plan critique (worktree)
 │   (you review plan + critique, then approve)
 ├─→ @sentinel agent   → runs in background (worktree)
 ├─→ @api-dev agent     → writes backend code
 ├─→ @ui-dev agent    → writes frontend code
 ├─→ @tester agent    → writes tests
 ├─→ @fixer agent          → lint + type + format
 ├─→ @reviewer agent       → blackbox code review (worktree)
 ├─→ @e2e-tester agent     → writes E2E tests (reuses Gherkish steps)
 ├─→ @fixer agent          → final pass
 └─→ /pr BOOM-123        → create PR
```

### How to Use

**Option A: Full pipeline via skill**

```
/impl BOOM-123
```

This walks you through every phase with gates between them.

**Option B: Manual agent invocation**

```
@researcher Research BOOM-123 and draft an implementation plan

(review plan, then...)

@api-dev Implement the plan: [paste or reference plan]

@tester Write tests for the files changed in this session

@reviewer Review all changes in this session

/validate all

/pr BOOM-123
```

**Option C: Targeted use**
Just use individual agents as needed:

```
@reviewer Look at my changes        # Quick review
@sentinel Analyze blast radius   # Before a risky change
/validate core                     # Check backend only
```

### Key Behaviors

- **Subagents cannot spawn subagents** — the main session delegates to each agent directly
- **Worktree agents** (reviewer, sentinel) get an isolated copy of the repo
- **Background agents** can run in parallel with your work — the sentinel is designed for this
- Each agent returns a structured report that the main session (or you) can act on

---

## Orchestration Mode 2: Agent Teams (Experimental)

For complex features where multiple agents need to investigate, discuss, and self-coordinate.

### Enable

Add to `.claude/settings.json` or `.claude/settings.local.json`:

```json
{
  "env": {
    "CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS": "1"
  }
}
```

### How It Works

Agent teams differ from subagents:

- **Teammates** have their own context windows and can message each other
- **Shared task list** lets teammates coordinate without a central orchestrator
- **Lead** (main session) creates the team and monitors progress
- Higher token cost but better for complex investigations

### When to Use Teams vs Manual

| Scenario                                | Use                          |
| --------------------------------------- | ---------------------------- |
| Straightforward feature with clear plan | Manual orchestration         |
| Bug with unclear root cause             | Agent team to investigate    |
| Large refactor touching many modules    | Agent team for parallel work |
| Quick bugfix or small feature           | Just use individual agents   |

### Example Team Session

```
Create an agent team to implement BOOM-456.

Teammates:
1. Research the issue and draft a plan (researcher)
2. Analyze blast radius and write preemptive regression tests (sentinel)
3. After the plan is approved, implement the backend changes (api-dev)
4. After the plan is approved, implement the frontend changes (ui-dev)
5. Review all code changes when implementation is complete (reviewer)
```

The lead coordinates and each teammate works independently with their own tools.

---

## Pipeline Flow Diagram

```
 ┌──────────────┐
 │ Requirements │ ← Orchestrator extracts Must / Must Not / Open Questions
 └──────┬───────┘
        ▼
 ┌─────────────┐     ┌──────────────┐
 │ researcher  │────▶│    critic     │ ← Independent critique (worktree)
 └─────────────┘     └───────┬──────┘
      ▲                      │
      │               ┌──────┴──────┐
      │ REVISE/       │  VERDICT?   │    ← Automated loop (max 3 rounds)
      └─ REJECT ──────│             │
                      └──────┬──────┘
                             │ APPROVE
                             ▼
                      ┌────────────┐
                      │ User sees  │ ← Plan + review presented (proceed is default)
                      │ final plan │
                      └─────┬──────┘
                            │
             ┌──────────────┼──────────────┐
             ▼              │              ▼
     ┌────────────┐         │     ┌─────────────┐
     │  sentinel  │         │     │  api-dev /  │
     │ (background│         │     │   ui-dev    │
     │  worktree) │         │     └──────┬──────┘
     └──────┬─────┘         │            │
            │               │            ▼
            │ report        │     ┌────────────┐
            │               │     │   fixer    │ ← typecheck + lint + deslop
            │               │     └──────┬─────┘
            │               │            ▼
            │               │     ┌────────────┐
            │               └────▶│  reviewer  │ ← blackbox code review (worktree)
            │                     └──────┬─────┘
            │                            │
            │          ┌─────────────────┤
            │          │ REQUEST_CHANGES │
            │          │   → loop back   │
            │          └─────────────────┤
            │                            │ APPROVE
            ▼                            ▼
     ┌──────────────────────────────────────┐
     │  tester + e2e-tester                 │ ← feature tests + regression tests
     │  (sentinel report feeds gap coverage)│    from sentinel coverage gaps
     └──────────────┬───────────────────────┘
                    ▼
             ┌────────────┐
             │   fixer    │ ← final pass (conditional)
             └──────┬─────┘
                    ▼
             ┌────────────┐
             │  publisher │ ← commit + PR
             └────────────┘
```

---

## Customization

### Adding a New Agent

Create `.claude/agents/{name}.md` with frontmatter:

```yaml
---
name: my-agent
description: What this agent does and when to use it
tools: Read, Edit, Write, Bash, Grep, Glob
model: opus
---
Agent instructions here...
```

### Adding a New Skill

Create `.claude/skills/{name}/SKILL.md` with frontmatter:

```yaml
---
name: my-skill
description: What this skill does
user-invocable: true
argument-hint: '[args]'
---
Skill instructions here...
```

### Adding a Hook

Edit `.claude/settings.json` under the `hooks` key. See existing hooks for patterns.
Hook scripts go in `.claude/hooks/` and must be executable (`chmod +x`).
