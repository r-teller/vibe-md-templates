# Backend Reference

Purpose: Detailed backend context — API routes, service patterns, and conventions. Read `architecture.md` first for the high-level overview.

> This file grows as the project evolves. Start with the sections that apply and add detail as patterns emerge.

---

## API Routes

| Method | Path | Description | Auth Required |
|--------|------|-------------|---------------|
| [GET] | [/api/v1/resource] | [What it does] | [Yes/No] |

---

## Service Pattern

[Describe the standard pattern for services in your backend. Example:]

```
Routes → orchestration only (validate input, call service, return response)
Services → business logic + access control + DB operations
Models → data definitions + relationships
```

---

## Conventions

- [e.g., All routes use Conventional Commits in docstrings]
- [e.g., Services verify access before data operations]
- [e.g., Use `def` unless the function body contains `await`]

---

## Key Modules

| Module | Purpose | Key Files |
|--------|---------|-----------|
| [e.g., auth] | [Authentication and authorization] | [app/auth/] |
