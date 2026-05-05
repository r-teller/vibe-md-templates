# Work-in-Progress Scripts

Scripts in this directory are **experimental and not yet production-ready**. They run, but their behavior across edge cases hasn't been validated against the breadth of real-world projects we expect the supported scripts (`scripts/bootstrap.sh`, `scripts/prd-builder.sh`) to handle.

Use them with the understanding that:

- Their flags, output, and merge behavior may change without deprecation notice.
- They may produce surprising results on projects with unusual layouts.
- They may not handle all tracker / metrics / tier combinations correctly.
- File paths in their generated artifacts (plans, prompts) reference `scripts/WIP/...`.

## Contents

| File | Purpose |
|------|---------|
| `convert.sh` | Add the kit to an existing project (or migrate it to a different tier). Stages templates, computes a per-file plan, hands off to Claude for the merge. |
| `convert.md` | Operating spec Claude reads when invoked by `convert.sh`. |
| `update.sh` | Update an existing kit-managed project to the latest kit version. Stages templates, computes the plan, hands off to Claude for per-file merge decisions. |
| `update.md` | Operating spec Claude reads when invoked by `update.sh`. |
| `UPDATE_REQUIREMENTS.md` | Background and requirements for the `update.sh` workflow. |

## When you need them anyway

The supported entrypoint, `scripts/bootstrap.sh`, is for *new* projects only. If you have an existing project, you currently have two options:

1. **Use `scripts/WIP/convert.sh`** with the caveats above. Useful for projects you don't mind redoing if the script gets it wrong.
2. **Copy templates manually** — `cp -r templates/<tier>/. my-project/.claude/` and edit by hand. Slower but predictable.

Once these scripts mature, they'll move back to `scripts/`.
