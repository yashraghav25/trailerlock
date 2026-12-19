<div align="center">

![trailerlock logo: a padlock whose keyhole is a git commit](logo.svg)

</div>

# trailerlock

**`CLAUDE.md` asks Claude nicely. trailerlock enforces it, for everyone and every tool.**

trailerlock keeps unwanted trailer lines, such as `Co-Authored-By:` and `Claude-Session:`, out of your commit messages. A repository declares the trailers it doesn't accept in a `.trailer-guard` file. A `commit-msg` hook refuses those commits on each developer's machine, and a GitHub Actions check refuses them on pull requests, where nobody can skip it.

This plugin helps Claude set trailerlock up and commit within its rules.

## Skills

- **`/trailerlock:setup`**: asks which trailers to block (all co-authors, or only AI ones), writes `.trailer-guard`, and installs the hook. It also adds the CI check, adds a short section to the repository's `AGENTS.md` or `CLAUDE.md` so every AI tool knows the policy, and offers to turn off Claude Code's own `Co-Authored-By` and `Claude-Session` trailers. You can also just ask Claude to set up trailerlock.
- **`commit-rules`**: Claude loads this on its own when it commits in a repository that uses trailerlock. It reads the policy, leaves blocked trailers out, fixes a rejected commit properly, and never bypasses the check with `--no-verify` or by editing the policy.

## What it runs and where it connects

The plugin is two Markdown skills. It has no hooks and runs nothing on its own. It collects no data and sends nothing anywhere.

The plugin downloads nothing. The git hook comes from the trailerlock repository at a fixed release tag. In a repository that uses the pre-commit framework, Claude adds trailerlock to its config and pre-commit downloads the hook. Otherwise, Claude points you to the installer instructions in the trailerlock README, and you install the hook yourself. Setup writes `.trailer-guard` and, if you choose, the CI workflow, an instructions section and Claude Code's attribution settings. Every command is shown to you before it runs.

## More

Documentation, the policy format and the source of the git hook are in the trailerlock repository: https://github.com/yashraghav25/trailerlock

MIT License.
