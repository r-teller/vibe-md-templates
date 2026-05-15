# Coding Standards

Purpose: This file defines the coding constraints for this project. Each rule follows a contract format so it's explicit, enforceable, and verifiable.

> Standards prevent AI drift across sessions. Without them, each session may solve the same problem differently. Write rules you're willing to defend — if a rule isn't worth enforcing, it's not worth writing.

---

## How to Use This File

Each standard is written as a **constraint contract**:

| Column | What it means |
|--------|---------------|
| **Constraint** | What must always be true |
| **Enforced By** | How it's checked (linter, test, code review, semgrep) |
| **Lives In** | Where in the codebase this applies |
| **Verify With** | Command or step to confirm compliance |

### Promoting Rules

New patterns start in **Candidate Rules** (observed but not yet enforced). When a pattern proves valuable across 3+ instances, promote it to a full constraint with enforcement.

---

## Backend Standards

| Constraint | Enforced By | Lives In | Verify With |
|------------|-------------|----------|-------------|
| Routes are orchestration only — no business logic, no direct DB queries | Code review | `api/` or `routes/` | Grep for DB calls in route files |
| Services verify access before data operations | Code review | `services/` | Check that access checks precede data mutations |
| _Add your project's constraints here_ | | | |

---

## Frontend Standards

| Constraint | Enforced By | Lives In | Verify With |
|------------|-------------|----------|-------------|
| Components handle loading, empty, and error states | Code review | `components/` | Visual check for each state |
| _Add your project's constraints here_ | | | |

---

## Data Layer Standards

| Constraint | Enforced By | Lives In | Verify With |
|------------|-------------|----------|-------------|
| Migrations are reversible — every `up` has a `down` | Code review | `migrations/` | Run migrate up then down |
| _Add your project's constraints here_ | | | |

---

## Candidate Rules

Rules observed during development but not yet promoted to full constraints. Track evidence here and promote when the pattern is confirmed.

| Rule | Evidence | Promotion Criteria |
|------|----------|--------------------|
| _Example: Always use parameterized queries_ | _Saw raw string interpolation cause issues in PR #12_ | _Promote after adding sqlfluff or semgrep rule_ |

---

## Reference Implementations

When a constraint has a canonical example in the codebase, link it here so new code clones the pattern rather than inventing from scratch.

| Pattern | File Path | Why It's Canonical |
|---------|-----------|-------------------|
| _Example: Service with access check_ | `services/projects.py:45` | _Shows access verification → data operation → commit pattern_ |

---

## Verification

How to check standards compliance:

- **Linter:** [e.g., `npm run lint`, `ruff check .`]
- **Type Check:** [e.g., `npx tsc --noEmit`, `mypy .`]
- **Semgrep:** [e.g., `semgrep --config .semgrep.yml`] (optional — add rules as patterns stabilize)
- **Manual Review:** Check candidate rules during PR review
