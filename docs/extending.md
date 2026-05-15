# Extending the Kit

How to add custom skills, agents, rules, and override workflow opinions.

---

## Adding a Custom Skill

Skills are interactive dispatchers that users invoke with `/skill-name`. They route requests to specialist agents.

1. Create the skill directory and file:
   ```
   .claude/skills/my-skill/SKILL.md
   ```

2. Add YAML frontmatter:
   ```yaml
   ---
   name: my-skill
   description: What it does and when to use it
   context: fork
   model: sonnet
   ---
   ```

3. Add a routing map in the body that maps user intent to specialist agents.

4. Create specialist agents (see below) that the skill dispatches to.

**Reference:** See `.claude/skills/scribe/SKILL.md` for a complete example.

---

## Adding a Custom Agent

Agents are specialist workers that run in their own context. They're dispatched by skills or commands via the Task tool.

1. Create the agent file:
   ```
   .claude/agents/my-agent.md
   ```

2. Add YAML frontmatter:
   ```yaml
   ---
   name: my-agent
   description: What it does
   tools: Read, Grep, Glob, Bash
   model: sonnet
   ---
   ```

3. Write the agent's instructions in the body: what it reads, what it produces, and its constraints.

**Reference:** See `.claude/agents/navigator.md` for a simple read-only agent, or `.claude/agents/scribe/scribe-prd.md` for a specialist that writes files.

---

## Adding Custom Rules

Any `.md` file in `.claude/rules/` is auto-loaded by Claude Code into every conversation. To add a new rule:

1. Create a file in `.claude/rules/`:
   ```
   .claude/rules/my-convention.md
   ```

2. Write the constraint clearly. Good rules are:
   - Specific ("routes must not contain DB queries" not "keep code clean")
   - Enforceable (can be checked by a linter, test, or code review)
   - Justified (explains why, not just what)

**Existing rules:** `workflow.md` (process index), `workflow-{planning,execution,session,agents}.md` (Scale only), `standards.md` (coding constraints), `development-standards.md` (Scale only — CORRECT/WRONG patterns), `pull-requests.md` (PR format), `work-item-templates.md` (Scale only — work item templates, cynefin, sizing, readiness).

---

## Overriding Workflow Opinions

`rules/workflow.md` is a rule file you own. The kit ships with opinionated defaults that you can change:

| Opinion | Where | How to override |
|---------|-------|----------------|
| Branch naming (`feature/<id>-<desc>`) | Section 3 | Edit the convention to match your team's style |
| Commit format (Conventional Commits) | Section 6 | Replace with your preferred format |
| Merge strategy (squash and merge) | Section 3, PR subsection | Change to merge commits, rebase, etc. |
| Execution order (schema -> API -> tests -> UI) | Section 4 | Reorder for your stack |
| Beads as issue tracker | Throughout | See "Don't use beads?" callout in Section 1 |

Edit the sections directly. The file is yours — the kit won't overwrite it during upgrades.

---

## Adding Custom Commands

Commands are simpler than skills — markdown files that become slash commands.

1. Create a file in `.claude/commands/`:
   ```
   .claude/commands/my-command.md
   ```

2. Add YAML frontmatter:
   ```yaml
   ---
   description: What this command does
   ---
   ```

3. Write the instructions Claude should follow when the user types `/my-command`.

Use `$ARGUMENTS` in the body to capture what the user types after the command name.

**Reference:** See `.claude/commands/story.md` for a conversational command, or `prompts/create-command.prompt` for an interactive command builder.
