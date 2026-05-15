# Architecture Overview

Purpose: High-level system context for quick orientation. Answers: "What is this? How does it fit together? How do I run it?"

> This is the first file a new session should read. Keep it to one page of essentials. Detailed domain docs (backend.md, frontend.md, data-model.md) go deeper.

---

## What We're Building

- **Project Name:** [e.g., "AI-Centric Personal Finance Dashboard"]
- **One-Sentence Summary:** [e.g., "A document-first finance dashboard that uses AI to extract data from uploaded statements."]
- **Programming Languages:**
  - **Backend:** [e.g., Python 3.12]
  - **Frontend:** [e.g., TypeScript 5.x]
- **Main Frameworks/Tools:**
  - **Backend:** [e.g., FastAPI + SQLAlchemy + Alembic]
  - **Frontend:** [e.g., React 19 + Vite + shadcn/ui + Tailwind]
  - **Auth:** [e.g., Keycloak, Supabase Auth, NextAuth]
  - **Database:** [e.g., PostgreSQL 16]
  - **Queue/Async:** [e.g., Redis + ARQ, Celery, Bull]
  - **Storage:** [e.g., MinIO, S3, local filesystem]

---

## Product Guidance

### Vision

[2-3 sentences: What is this product and why does it exist?]

### Product Principles

1. [Principle 1 — e.g., "Privacy-first: users control what data enters the system"]
2. [Principle 2 — e.g., "AI-augmented, human-confirmed: AI suggests, humans review"]
3. [Principle 3]

### Explicit Exclusions

| Excluded Feature | Rationale | Status |
|-----------------|-----------|--------|
| [Feature] | [Why it's excluded] | Permanent / Deferred |

### Target Personas

| Persona | Description | Priority |
|---------|-------------|----------|
| [Primary user] | [Who they are and what they need] | Primary |
| [Secondary user] | [Who they are] | Secondary |

---

## Technology Decisions

Before adding a new library, check this table — the problem may already be solved.

| Category | Component | Version | Rationale |
|----------|-----------|---------|-----------|
| **Language** | [e.g., Python] | [e.g., 3.12] | [Why this language] |
| **Language** | [e.g., TypeScript] | [e.g., 5.x] | [Why this language] |
| **Runtime** | [e.g., Node.js] | [e.g., 22.x] | [Runtime for frontend/tooling] |
| **Framework** | [e.g., FastAPI] | [e.g., 0.115] | [Why this framework] |
| **Database** | [e.g., PostgreSQL] | [e.g., 16] | [Why this DB] |
| **ORM** | [e.g., SQLAlchemy] | [e.g., 2.0] | [Why this ORM] |
| **UI Library** | [e.g., React] | [e.g., 19] | [Why this UI lib] |
| **Styling** | [e.g., Tailwind CSS] | [e.g., 3.4] | [Why this styling approach] |

> **Update strategy:** Dependencies are updated manually. Before updating a major version, test the application. Run `npm audit` / `pip audit` periodically for security vulnerabilities.

---

## How to Run

### Prerequisites

- [e.g., Docker, Node.js 22+, Python 3.12+]

### Local Development

```bash
# Install dependencies
[e.g., npm install && cd backend && pip install -r requirements.txt]

# Start services
[e.g., docker-compose up -d]

# Start backend
[e.g., cd backend && uvicorn app.main:app --reload --port 8000]

# Start frontend
[e.g., cd frontend && npm run dev]
```

- **Backend:** [e.g., http://localhost:8000]
- **Frontend:** [e.g., http://localhost:5173]
- **API Docs:** [e.g., http://localhost:8000/docs]

### Environment Health Checks

Used by `/leroy` and `/gogogo` to verify the dev environment is ready. Update this table when adding new services.

| Service | Check Command | Expected |
|---------|--------------|----------|
| [e.g., Backend] | `curl -s http://localhost:8000/health` | `{"status": "healthy"}` |
| [e.g., Frontend] | `curl -s http://localhost:5173 >/dev/null && echo "running"` | `running` |
| [e.g., Database] | `docker ps --format "{{.Names}} {{.Status}}" \| grep postgres` | `Up ... (healthy)` |
| [e.g., Redis] | `docker ps --format "{{.Names}} {{.Status}}" \| grep redis` | `Up ... (healthy)` |
| [e.g., .env] | `test -f backend/.env && echo "exists"` | `exists` |

---

## System Architecture

```
[ASCII diagram of your system — example below]

┌──────────┐    ┌──────────┐    ┌──────────┐
│ Frontend │───▶│ Backend  │───▶│ Database │
│ React    │    │ FastAPI  │    │ Postgres │
└──────────┘    └────┬─────┘    └──────────┘
                     │
                ┌────▼─────┐
                │ Workers  │
                │ ARQ/Redis│
                └──────────┘
```

---

## Directory Structure

```
project/
├── backend/           # [Description]
│   ├── app/           # [Description]
│   ├── tests/         # [Description]
│   └── alembic/       # [Description]
├── frontend/          # [Description]
│   ├── src/           # [Description]
│   └── e2e/           # [Description]
├── .claude/           # Claude Code context
└── docker-compose.yml
```

---

## Deployment

- **Hosting:** [e.g., AWS, GCP, Vercel, self-hosted]
- **CI/CD:** [e.g., GitHub Actions, GitLab CI]
- **Environments:** [e.g., local, staging, production]
- **Secrets:** [e.g., stored in AWS Secrets Manager, .env files locally]

---

## Related Context Files

For deeper detail, see:
- **`backend.md`** — API routes, service patterns, Python conventions
- **`frontend.md`** — Pages, components, TypeScript conventions
- **`data-model.md`** — Database schema, entity relationships, migrations
- **`security.md`** — Auth, secrets, data sensitivity
- **`tests.md`** — Testing strategy and frameworks
