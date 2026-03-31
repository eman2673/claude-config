---
name: doc-conventions
description: >
  Documentation conventions for Boom — PR bodies, README files, and other
  human-facing documents. Covers tone, structure, and emoji use. Does NOT
  apply to agent/skill markdown files or commit messages.
user-invocable: false
---

# Documentation Conventions

Use this skill when writing PR bodies, README files, changelogs, or any
other human-facing document. ✍️

**Does not apply to**: agent/skill markdown files (those are AI instructions,
not documents), commit message subjects, or inline code comments.

## Tone & voice

- **Direct and factual** — describe what something does and why, not how impressive it is
- **Present tense** — "adds a retry limit" not "added a retry limit"
- **Active voice** — "the fixer runs lint" not "lint is run by the fixer"
- Avoid filler: _"simply"_, _"just"_, _"easy"_, _"straightforward"_, _"obviously"_
- Avoid certainty theater: _"ensures"_, _"guarantees"_, _"always works"_ unless literally true

## Structure

- Sentence case for headings: `## Blast radius analysis` not `## Blast Radius Analysis`
- Bullet lists for unordered items; numbered lists only when sequence matters
- Keep list items parallel in grammatical form
- Always specify the language on code blocks (`bash`, `ts`, `graphql`, etc.)
- Inline backticks for: file paths, command names, variable names

## Emoji use 🎨

Use approximately **1 emoji per 100 words** — a loose budget, not a rule.
The goal is visual punctuation in long documents, not decoration on every line.

Where they work well:

- Section openings that would otherwise be a wall of text
- Marking distinct categories in a list (e.g. ✅ pass / ❌ fail)
- The end of a summary sentence when the content warrants a light touch

Where to avoid them:

- Inline code, variable names, or file paths
- Two emojis in the same sentence

Prefer semantic emojis that reinforce meaning. Avoid 🚀 (overused), 💡 (condescending),
✨ (vague). Prefer: ✅ ❌ 📋 🔍 ⚠️ 🔧 📄

## PR bodies 🔍

A good PR body answers: _What changed? Why? How do I verify it?_

- **Description**: one-paragraph overview + bullet list of specific changes
- **Related issue**: always link the Linear issue if one exists
- **Type of change**: check the applicable box(es) — don't leave all boxes empty
- **Testing**: be specific — name the test files added, flows covered, or manual steps
- **Additional notes**: trade-offs, follow-up work, or approach context. Omit entirely if nothing to add.

Avoid restating the PR title as the description, vague testing notes like
"tested locally", or leaving template placeholder text in the body.
