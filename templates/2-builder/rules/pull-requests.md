# Pull Requests

When creating a pull request, always use the template at `.github/PULL_REQUEST_TEMPLATE.md` to structure the PR body. Do not ask the user for the format — read the template and fill it in based on the work done.

Fill in all sections:
- **Summary** from commit messages and bead descriptions
- **Changes** with bead IDs, problem/solution for each
- **Files Changed** table from git diff
- **Beads** section with planned, discovered, and deferred issues
- **Test Plan** from the verification steps performed during wrapup

If the template file doesn't exist, use a minimal format: Summary, Changes, Test Plan.

---

## Confirmation Gates (Publication Intent)

Some actions move work from "private/local" to "the team is being asked to review, approve, or act on this." These are publication events and ALWAYS require explicit user confirmation before execution, regardless of any standing autonomy instruction. Routine sync/storage operations are not gated.

The test is **publication intent**: does this action signal "review this / approve this / take action on this"? If yes, gate. If it's storage or sync, don't. Procedural step lists (e.g. workflow.md Section 3, Section 7) describe the eventual flow from local work to merged PR — they do NOT authorize chaining the public steps without a user checkpoint.

### What's gated, what isn't

| Action | Gated? | Why |
|--------|--------|-----|
| Edit / Write / Read files | No | Local |
| `git add`, `git commit` | No | Local |
| Run tests, linters, build | No | Local |
| `bd` updates (status, comments, sync) | No | Local or routine sync of work-tracking DB |
| `git push` to a feature branch (any number of times) | **No** | Storage/sync; the branch is just where the work lives until a PR points at it |
| `git push --force` (any branch) | **Yes** | Destructive; can overwrite others' commits |
| `git push` to `main` / protected branch | **Yes** | Bypasses PR review entirely |
| `gh pr create` (including `--draft`) | **Yes** | The publication event |
| `gh pr ready` (lift draft → ready) | **Yes** | Same publication event, different command |
| `gh pr edit` (title or body changes) | **Yes** | Visible change to a public artifact |
| `gh pr comment` / `gh pr review` | **Yes** | Visible action; may notify others |
| `gh pr merge` | **Yes** | Usually the user does this via UI; if you do it, ask |
| `gh pr close` / `gh pr reopen` | **Yes** | Visible state change, easy to do by accident |

### End-of-request rhythm

The natural unit for confirmation is the **request**, not the commit or push. Inside one request you may make many local commits and many feature-branch pushes — all proceed under autonomy. The gate fires once, at the end of the request, when handing back control:

1. **Finish the requested work.** Local edits, commits, tests, and feature-branch pushes happen freely.
2. **Summarize what was done** — what changed, what was verified, what is on the branch (and on origin if pushed).
3. **Check PR state.**
   - **No PR yet for this branch:** Ask: *"Work for [request] is done. Want me to open the PR?"* Wait for approval before `gh pr create`.
   - **PR already exists for this branch:** Ask: *"Work for [request] is done. N new commits since the PR was opened. Want me to update the PR title/body to reflect the new work?"* Wait for approval before `gh pr edit`.
4. **Wait** for explicit approval before each gated action. Approval for one gated action does not carry to the next.

### Post-PR updates: re-review the full template

When the user approves a post-PR update, do a full pass over `.github/PULL_REQUEST_TEMPLATE.md` against cumulative work-since-PR — not a one-line append. Walk every section (Summary, Changes, Schema/API, Files Changed, Beads, Test Plan, Deploy Notes), decide which need updating, present the diff, then run `gh pr edit` after approval.

### Autonomy is scope, not publication

A standing instruction like "work without stopping for clarifying questions" is scope authorization — approval to make judgment calls about approach, file structure, naming, sequencing. It is NOT push-to-protected, force-push, PR-create, PR-edit, or PR-merge authorization. "Ship it" approves one gated action in the immediate context; it does not stand for the rest of the session.
