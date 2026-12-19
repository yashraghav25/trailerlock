<!--
Paste this section into the file your AI coding tools read: AGENTS.md,
CLAUDE.md, .github/copilot-instructions.md, or a Cursor rule. The paths assume
the hook was installed with install.sh; adjust them for pre-commit setups.
-->

## Commit messages

This repository enforces a commit-trailer policy in `.trailer-guard`. A commit-msg hook checks every commit, and CI checks every pull request.

- Leave blocked trailer lines out of commit messages, including attribution trailers your tool adds by default. See the policy with `sh .git/hooks/trailer-guard.sh --validate`.
- Check a draft message: `printf '%s\n' "$MESSAGE" | sh .git/hooks/trailer-guard.sh -` (exit 0 passes).
- If a commit is rejected, fix the message and commit again: `sh .git/hooks/trailer-guard.sh --fix "$(git rev-parse --git-dir)/COMMIT_EDITMSG" && git commit -F "$(git rev-parse --git-dir)/COMMIT_EDITMSG"`.
- Never use `git commit --no-verify`, and never edit `.trailer-guard` or the hook to get a commit through. Ask the user.
- If the hook shows a numbered menu, run the commit again with `TRAILER_GUARD_INTERACTIVE=false`.
