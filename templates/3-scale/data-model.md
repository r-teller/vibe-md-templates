# Data Model Reference

Purpose: Database schema, entity relationships, and migration conventions. Read `architecture.md` first for the high-level overview.

> This file grows as the project evolves. Update it when adding models or changing relationships.

---

## Entity Relationship Overview

```
[ASCII ERD — example below]

┌──────────┐     ┌──────────────┐     ┌──────────┐
│  User    │────▶│  Household   │◀────│  Person  │
└──────────┘     └──────┬───────┘     └──────────┘
                        │
                 ┌──────▼───────┐
                 │  Document    │
                 └──────┬───────┘
                        │
                 ┌──────▼───────┐
                 │ Transaction  │
                 └──────────────┘
```

---

## Models

| Model | Table | Purpose | Key Relationships |
|-------|-------|---------|-------------------|
| [User] | [users] | [Authentication identity] | [has_many: households] |
| [Document] | [documents] | [Uploaded financial statement] | [belongs_to: household] |

---

## Enums

| Enum | Values | Used By |
|------|--------|---------|
| [e.g., DocumentStatus] | [pending, processing, complete, failed] | [Document.status] |

---

## Migration Conventions

- [e.g., Alembic autogenerate, then review before applying]
- [e.g., Every `up` must have a reversible `down`]
- [e.g., Never rename columns — add new, migrate data, drop old]
- [e.g., Enum additions require separate commit before use (PostgreSQL limitation)]

---

## Design Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| [e.g., Soft deletes] | [deleted_at timestamp] | [Audit trail, recovery] |
| [e.g., UUID primary keys] | [uuid4] | [No sequential ID leakage] |
