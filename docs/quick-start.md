# Quick Start

Get up and running with vibe-md-templates in under 5 minutes.

## Key Concepts (60-second version)

- **`.claude/` directory** — Claude Code automatically reads files in this folder to understand your project. Think of it as Claude's memory.
- **Slash commands** — Type `/gogogo` in Claude Code and it runs the instructions in `.claude/commands/gogogo.md`. Saved prompts that automate workflows.
- **Templates** — Pre-written files you fill in with your project details (what you're building, how it's built, security rules, etc.).
- **Rules** — Files in `.claude/rules/` that Claude Code loads into every conversation automatically. Constraints you never want forgotten.
- **Skills** — Interactive dispatchers (like `/scribe`) that route your request to the right specialist agent.
- **Agents** — Specialist workers that run in their own context to do focused tasks (review UI, draft a PRD, analyze your backlog).

## 1. Choose Your Tier

| Tier | Best For | Key Features |
|------|----------|-------------|
| **Starter** | Solo devs, small projects, trying it out | Core docs (PRD, infra, changelog). No dependencies. Simple slash commands. |
| **Builder** | Active projects, small teams | Full docs + security, tests. Beads issue tracking. Skills and agents (scribe, quartermaster, herald). |
| **Scale** | Large projects, multi-agent workflows | Architecture split (backend, frontend, data-model), bead templates with sizing and readiness gates, multi-agent coordination, Playwright integration. |

Not sure? Start with the bootstrap (step 3) and it will recommend a tier.

## 2. Clone the Repo

```bash
git clone https://github.com/kylemoschetto/vibe-md-templates.git
```

## 3. Bootstrap (Recommended)

Run the bootstrap script from the starter kit directory:

```bash
cd vibe-md-templates
./bootstrap.sh                          # Interactive — asks tier + tracker
./bootstrap.sh ~/my-plan.md             # With a source doc to pre-populate from
./bootstrap.sh --tier builder --tracker beads  # Skip prompts
./bootstrap.sh --dry-run --tier scale   # Preview without changes
```

The script checks prerequisites, asks what you're building and how you want to track work, copies the right templates, and launches Claude Code to fill them in.

## 4. Manual Setup (Alternative)

Copy a tier's templates directly into your project:

```bash
# Starter
cp -r templates/1-starter/* my-project/.claude/

# Builder
cp -r templates/2-builder/* my-project/.claude/

# Scale
cp -r templates/3-scale/* my-project/.claude/
```

## 5. Dependencies (Builder/Scale Only)

If you chose Beads as your tracker, `bootstrap.sh` will check for and offer to install Dolt and Beads. If you skipped this or chose a different tracker, you can always add beads later:

```bash
brew install dolt                # macOS (see docs.dolthub.com for Linux)
npm install -g beads-ts
bd quickstart
```

## 6. Start Building

Open Claude Code in your project and run:

```
/gogogo
```

This starts a full session -- reads your docs, checks for pending work, and gets you oriented.

---

For detailed template documentation, see [template-guide.md](template-guide.md).

For command and skill reference, see [commands-guide.md](commands-guide.md).
