# Templates

Templates are organized by project complexity. Each tier is a self-contained `.claude/` directory — copy the one that matches your project and you're ready to go.

## Choosing a Tier

> **What are you building?**

### 1-starter — "I'm exploring"

Demo, prototype, script, hackathon, learning exercise. Just you, lives days to weeks. If it breaks you restart.

**4 files:** claude.md, prd.md, infra.md, changelog.md

No beads, no rules, no security overhead. Get out of the way and let me build.

### 2-builder — "I'm shipping something"

Internal tool, MVP, side project with real users. Small team (1-5), lives weeks to months. If it breaks someone notices.

**8 files:** claude.md, prd.md, infra.md, security.md, tests.md, changelog.md, rules/workflow.md, rules/standards.md

Adds beads for issue tracking, coding standards to prevent AI drift, security basics, and a development workflow. Keeps sessions consistent without bureaucracy.

### 3-scale — "I'm running something"

Production app, enterprise system, SaaS. Multiple contributors, lives months to years. If it breaks users are affected and money/trust is at stake.

**11 files:** Everything in Builder plus sbom.md, starter-permissions.json, rules/bead-templates.md

Adds supply chain tracking, formal issue templates with sizing and readiness gates, pre-approved permissions, and multi-agent coordination.

## Quick Reference

| File | Starter | Builder | Scale | Purpose |
|------|:-------:|:-------:|:-----:|---------|
| claude.md | x | x | x | Master context — scoped per tier |
| prd.md | x | x | x | What we're building and why |
| infra.md | x | x | x | Language, framework, how to run |
| changelog.md | x | x | x | Version history |
| security.md | | x | x | Auth, secrets, data sensitivity |
| tests.md | | x | x | Testing strategy and frameworks |
| sbom.md | | | x | Approved technologies and versions |
| starter-permissions.json | | | x | Pre-approved Claude Code permissions |
| rules/workflow.md | | x | x | Dev workflow with beads integration |
| rules/standards.md | | x | x | Coding constraints (contract format) |
| rules/bead-templates.md | | | x | Issue templates, sizing, readiness gates |

## Tier-Specific Variations

Most files are identical across tiers — they're simply present or absent. Only these files have tier-specific content:

| File | What changes |
|------|-------------|
| **claude.md** | References only the files present in that tier |
| **prd.md** | Starter uses a simplified format; Builder/Scale use full user stories |
| **changelog.md** | Starter omits beads integration; Builder/Scale include issue logging |
| **rules/workflow.md** | Builder has base workflow; Scale adds multi-agent coordination + Playwright testing |

## Usage

```bash
# Copy your tier's templates to a new project
cp -r templates/2-builder/* my-project/.claude/

# Or use /bootstrap to do it interactively
```

## 0-legacy

The original flat templates from before the tier system. No longer updated. Kept for reference only.
