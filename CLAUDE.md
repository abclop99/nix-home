# Claude Code Guidance

The main agentic entry point is at @AGENTS.md.

## Sandbox & Environment Constraints (If Sandbox is Enabled)

If the project sandbox is enabled (`.claude/settings.local.json`):

- **External socket / tty commands:** Commands requiring unix sockets or
  `/dev/tty` (such as `hm-switch`, `hm-build`, signed `git commit`, or writing
  `.git/config`) may need sandbox consideration or per-call handling.
- **Temporary directories:** `$TMPDIR` may be unset or restricted; use
  `$CLAUDE_TMPDIR` instead for scratch paths.
- **Masked paths / Git status:** Blocked paths can appear as untracked
  `/dev/null` character devices in `git status`. Avoid `git add .` or
  `git add -A`; use selective staging (`git add <path>`).
- **Read-only bind mounts:** `.claude/{settings.json,skills,commands,agents}`
  are bind-mounted read-only inside the session. To modify them, stage changes
  in `$CLAUDE_TMPDIR` and copy them over from a shell.

## Repository Protections

- **Private files:** A pre-tool hook (`.claude/hooks/block-private.sh`)
  restricts direct edits on `private/` configuration paths. Always ask the user
  before attempting any changes to private files.
