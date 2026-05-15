# Example Projects

Complete examples showing how filled-in templates look for different project types. These use the **Starter** tier format for simplicity — Builder and Scale projects add rules/, skills/, and agents/ on top of the same core files.

## Available Examples

### Web App Example (`web-app-example/`)

**TaskFlow** — Personal Task Management App (React + Firebase)

Shows how to fill in templates for a modern web app with user authentication and data persistence. Good reference for: UI/UX specifications, auth requirements, component-based architecture.

### CLI Tool Example (`cli-tool-example/`)

**FileSort** — Intelligent File Organization CLI Tool (Python)

Shows how to structure templates for developer tools and system utilities. Good reference for: command-line interface design, cross-platform distribution, file system safety.

## How to Use

These are reference examples, not starting points. To set up a new project:

1. Run bootstrap — see [Quick Start](../docs/quick-start.md)
2. Reference these examples when filling in your templates

To study the examples:
```bash
# See how a web app fills in prd.md
cat examples/web-app-example/prd.md

# See how a CLI tool fills in infra.md
cat examples/cli-tool-example/claude.md
```

## Comparison

| Aspect | Web App | CLI Tool |
|--------|---------|----------|
| Target Users | End users via browser | Developers via terminal |
| UI/UX Focus | Visual design, responsive | Command structure, help docs |
| Security | User auth, data privacy | File system safety, input validation |
| Testing | User interaction, E2E | Command execution, edge cases |
| Distribution | Web deployment (Vercel) | Package managers (PyPI) |
