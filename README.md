# Claude Code Starter Kit

## What is Claude Code?

Claude Code is an AI assistant that runs in your terminal. Unlike ChatGPT or Claude.ai (which you use in a browser), Claude Code can read and edit files on your computer, run commands, and build software alongside you. You talk to it by typing messages, and it responds by reading your code, making changes, and running commands.

This starter kit gives Claude Code the context it needs to understand your project. Instead of explaining your codebase every session, you set up context files once and Claude remembers how you work, what you're building, and what standards to follow.

## Quick Start

**Prerequisites:**

Install [Claude Code](https://docs.anthropic.com/en/docs/claude-code) (the terminal AI assistant):
```bash
curl -fsSL https://claude.ai/install.sh | bash
```

That's all you need for Starter. Builder and Scale also use issue tracking — `bootstrap.sh` will check for and offer to install those dependencies when you pick your tier.

Never used a terminal? Open Terminal (Mac) or Windows Terminal (Windows), then paste the command above.

**New project:**

```bash
git clone https://github.com/kylemoschetto/vibe-md-templates.git
cd vibe-md-templates
claude
```

Then paste the contents of `bootstrap.md`. Claude will read your source material, recommend a tier, and set everything up.

**Existing project:**

Paste the contents of `convert.md` instead. It audits your current `.claude/` setup and merges in what you need without overwriting your configuration.

---

## Tiers

| | Starter | Builder | Scale |
|---|---------|---------|-------|
| **Who** | Just you | Small team (1-5) | Multiple contributors |
| **What** | Demo, prototype, hackathon | Real app with users | Production system |
| **Lifespan** | Days to weeks | Weeks to months | Months to years |
| **Templates** | 4 | 8 + 2 rules | 11 + 3 rules |
| **Commands** | 7 | 8 | 8 |
| **Skills/Agents** | -- | 3 skills, 9 agents | 3 skills, 9 agents |
| **Beads** | No | Yes | Yes |

> **What is Beads?** Beads (`bd`) is a lightweight issue tracker that lives in your repo, backed by [Dolt](https://www.dolthub.com/) (git-for-data). It solves the "what was I working on?" problem across sessions. Create a bead, work it, close it. The next session reads the backlog and picks up where you left off. Think of it as TODO comments that survive across sessions and track dependencies.

For a detailed breakdown of which files ship with each tier, see [templates/README.md](templates/README.md).

**Manual install** (without the bootstrap prompt):

```bash
cp -r templates/2-builder/* your-project/.claude/
```

---

## What You Get

### Session Lifecycle

- `/gogogo` -- Full session startup. Loads context, checks git status, reviews beads backlog, shows ready work.
- `/leroy` -- Lightweight startup via the navigator agent. Skips the ceremony, gets to work. (Builder+Scale)
- `/wrapup` -- Verification gate, handoff notes, retro. Commits changes, updates beads.

### Commands (All Tiers)

| Command | Purpose |
|---------|---------|
| `/gogogo` | Start a work session |
| `/wrapup` | End session with handoff |
| `/story` | Create a new user story |
| `/setup-statusline` | Configure token usage status bar |
| `/create-prompt` | Build an effective prompt from a rough idea |
| `/create-research-prompt` | Build a prompt for deep research tasks |
| `/improve-prompt` | Analyze and fix an underperforming prompt |

### Additional Commands (Builder+Scale)

| Command | Purpose |
|---------|---------|
| `/leroy` | Lightweight session startup via navigator |

### Skills (Builder+Scale)

**Scribe** -- Document creation and planning. Drafts PRDs, executive briefs, planning sessions. Owns all beads write operations.

**Quartermaster** -- Technical architecture and backlog analysis. Reviews code, evaluates feature fit, identifies tech debt. Read-only on beads; hands off to Scribe for issue creation.

**Herald** -- UI/UX and accessibility. Reviews interfaces, checks a11y compliance, suggests improvements.

### Agents (Builder+Scale)

Each skill dispatches to specialist agents. The **navigator** agent coordinates session flow and routes work.

Skills and agents live inside the tier directory and are copied to your project alongside everything else -- no separate install step.

### Rules (Builder+Scale)

- **workflow.md** -- Development workflow with beads integration and session conventions.
- **standards.md** -- Coding constraints as contracts to prevent AI drift.
- **work-item-templates.md** (Scale only) -- Formal work item templates with cynefin classification, sizing, stub workflow, and readiness gates. Tracker-aware (beads or none).

---

## Repository Layout

```
vibe-md-templates/
  bootstrap.md              Set up a new project (tier-aware)
  convert.md                Add kit to existing project (tier-aware)
  templates/
    0-legacy/               Pre-tier flat templates (archived)
    1-starter/              4 templates, 7 commands
    2-builder/              8 templates, 2 rules, 8 commands, 3 skills, 9 agents
    3-scale/                11 templates, 3 rules, 8 commands, 3 skills, 9 agents
    README.md               Tier selection guide and file matrix
  docs/                     Guides: quick-start, commands, templates, statusline
  examples/                 Sample project setups (web app, CLI tool)
  prompts/                  Interactive setup helpers (copy-paste versions)
```

---

## Troubleshooting

**Claude does not read my templates** -- Ensure files are in `.claude/` at your project root, not nested deeper. Check that `claude.md` references the correct filenames for your tier.

**Beads commands fail** -- Run `bd --version` to confirm installation. Run `bd quickstart` inside your project directory. Beads is not required for the Starter tier.

**Slash commands not found** -- Commands must be in `.claude/commands/` inside your project. Restart Claude Code after adding new commands.

---

## Contributing

1. Fork the repository
2. Create a feature branch
3. Submit a pull request

---

## Resources

- [Claude Code Documentation](https://docs.anthropic.com/en/docs/claude-code)
- [Beads Issue Tracker](https://github.com/steveyegge/beads)
- [Tier Selection Guide](templates/README.md)
- [Guides](docs/)
- [Examples](examples/)

## License

MIT License -- free to use, modify, and distribute.
