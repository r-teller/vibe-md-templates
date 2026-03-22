---
description: Wrap up the current session - commit changes, update docs, and prepare for next session
tier: starter
version: 1.0.0
created: 2026-03-21
changelog:
  - 1.0.0 (2026-03-21): Initial tiered version
---

## Session Wrap-Up Checklist

Please perform the following wrap-up tasks to close this session cleanly:

### 1. Git Status
- Run `git status` to check for any uncommitted changes
- If there are changes, stage and commit them using Conventional Commits format
- Ensure all work is captured in meaningful commits

### 2. Documentation Updates
- Update `.claude/changelog.md` with entries for any completed features or bug fixes from this session

### 3. Sync and Push
Ensure all work is synced and pushed to remote:
```bash
git pull --rebase
git push
git status  # Must show "up to date with origin"
```

**Critical:** Work is NOT complete until `git push` succeeds.

### 4. Session Summary
Provide a brief summary including:
- **Completed:** What was accomplished in this session
- **In Progress:** Any work that is partially complete and its current state
- **Next Steps:** Clear list of what to work on next

### 5. Handoff Message
End with a clear one-line handoff message that can be used to resume work, such as:
"Ready to resume. Next session: [specific task or feature to continue]"
