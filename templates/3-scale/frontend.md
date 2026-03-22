# Frontend Reference

Purpose: Detailed frontend context — pages, components, and conventions. Read `architecture.md` first for the high-level overview.

> This file grows as the project evolves. Start with the sections that apply and add detail as patterns emerge.

---

## Pages

| Route | Page | Purpose |
|-------|------|---------|
| [/] | [Home] | [What this page does] |
| [/dashboard] | [Dashboard] | [What this page does] |

---

## Component Patterns

[Describe the standard component patterns. Example:]

- **Dialog pattern:** [Reference file, e.g., `TaskEditDialog.tsx`]
- **Form pattern:** [Validation approach, error handling]
- **State management:** [e.g., useState for local, React Query for server state]
- **Error handling:** [e.g., useToast() with destructive/default variants]

---

## Conventions

- [e.g., Components handle loading, empty, and error states]
- [e.g., API calls go through service files, not directly in components]
- [e.g., All user-facing text uses i18n keys]

---

## Key Components

| Component | Purpose | Location |
|-----------|---------|----------|
| [e.g., DataTable] | [Reusable table with sorting/filtering] | [components/ui/] |
