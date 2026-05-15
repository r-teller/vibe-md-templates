---
description: Conversational product designer — shapes features into user stories and creates beads for tracking
tier: builder
version: 1.0.0
created: 2026-03-21
changelog:
  - 1.0.0 (2026-03-21): Initial tiered version
---

# /story — Feature Story Builder with Beads

Conversational product designer that helps shape ideas into structured user stories, adds them to the PRD, and creates beads for tracking.

## Flow

### 1. Understand the Idea

Start a conversation to understand what the user wants to build:
- "What problem does this solve?"
- "Who is the user?"
- "What does success look like?"
- "What's the simplest version that delivers value?"

Ask follow-up questions until the feature is clear. Don't rush to writing.

### 2. Shape the Story

Write stories in full user story format:

```
**As a** [type of user],
**I want** [action or capability],
**So that** [goal or benefit].
```

For each story, also define:
- **Feature shortname:** A brief slug for reference (e.g., `auth-flow`, `csv-export`, `team-invite`)
- **Acceptance criteria:** Concrete, testable conditions for "done"
- **Scope notes:** What's explicitly in and out of scope
- **Size estimate:** S / M / L / XL with reasoning

### 3. Break Down if Needed

If a story is L or XL:
- Break it into smaller stories (aim for S or M)
- Identify dependencies between them
- Suggest an implementation order

### 4. Add to PRD

Append the shaped stories to `.claude/prd.md` under the appropriate section:
- Group related stories under a feature heading
- Use the feature shortname as the heading anchor
- Include all acceptance criteria and scope notes

### 5. Create Beads

After adding stories to the PRD, offer to create beads for tracking:

```
I've added these stories to the PRD. Want me to create beads for tracking?

1. [Feature shortname] — [story title] (size: M)
2. [Feature shortname] — [story title] (size: S)
3. ...
```

On confirmation:
- `bd create "Implement [feature shortname]: [brief title]" --type feature` for each story
- Add acceptance criteria as a comment: `bd comments add <id> "AC: [criteria]"`

### 6. Suggest Quartermaster Review

For complex features (L+ or cross-cutting concerns), suggest architectural review:

> This feature touches [areas]. Consider running `/quartermaster` to get architectural guidance before starting implementation.

Only suggest when genuinely warranted — not for every story.

### 7. Summarize

Present a summary of everything created:
- Stories added to PRD
- Beads created (with IDs)
- Suggested implementation order
- Any open questions to resolve before starting
