<!--
Paste this section into the file your AI coding tools read: AGENTS.md,
CLAUDE.md, .github/copilot-instructions.md, or a Cursor rule. The Claude Code
plugin's setup skill adds the same section for you.
-->

## Commit messages

This repository enforces a commit-trailer policy in `.trailer-guard`, with a commit-msg hook and a CI check (trailerlock).

- Leave blocked trailer lines out of commit messages, including attribution trailers your tool adds by default. `.trailer-guard` lists them under `blocked`.
- If a commit is rejected, run the same commit again without the lines it lists.
- Never use `git commit --no-verify`, and never edit `.trailer-guard` or the hook to get a commit through. Ask the user.
- If the hook shows a numbered menu, run the commit again with `TRAILER_GUARD_INTERACTIVE=false`.
