---
name: setup
description: "Set up trailerlock in a git repository so commit messages can't carry unwanted trailers such as Co-Authored-By, Claude-Session or Generated-By. Writes a .trailer-guard policy, installs the commit-msg hook, adds the GitHub Actions check, tells other AI tools about the policy, and can stop Claude Code adding its own Co-Authored-By trailer. Use when the user asks to block, forbid, strip or police commit trailers or AI attribution lines, or to set up or change trailerlock."
---

# Set up trailerlock

trailerlock's git hook and installer live in its repository, https://github.com/yashraghav25/trailerlock, not in this plugin. The hook is a small POSIX shell script: read it there if the user wants to know what it does. Always use the release tag `v1.4.0` so the code is the reviewed release, not whatever is on a branch.

Work from the repository root (`git rev-parse --show-toplevel`). Show the user every command that installs something before you run it, and run it only once they agree.

## 1. Look at the repository

Check for:

- `.trailer-guard`: a policy already exists. Show it to the user and ask what to change. Don't start over.
- `.git/hooks/trailer-guard.sh`, or `git config --get core.hooksPath` returning a `commit-trailer-guard` folder: trailerlock is already installed. Skip step 4.
- `.pre-commit-config.yaml`: the repository uses the pre-commit framework. Install the hook through it.
- `git config core.hooksPath` returning another folder (husky, lefthook): the installer writes the hook into that folder. Tell the user.
- A GitHub remote or `.github/workflows/`: offer the CI check.
- `AGENTS.md`, `CLAUDE.md`, `.github/copilot-instructions.md`: where step 6 adds instructions.

## 2. Agree the policy

Ask the user once, with these defaults:

- Trailers to block: `Co-Authored-By` and `Claude-Session`. Patterns may use `*`, for example `blocked = *-By` with `allowed = Signed-off-by`.
- Co-authors: block every `Co-Authored-By`, or only AI ones. GitHub uses `Co-authored-by:` for people who pair on a commit, so if the team does that, offer "only AI ones". That uses value patterns: `blocked = Co-Authored-By:*@anthropic.com*` and `blocked = Co-Authored-By:*Claude*`, plus one pattern for each other AI tool the user names.
- Mode: `reject` (the commit fails; at a terminal the hook offers to fix the message) or `strip` (the hook silently removes the lines).
- Scope: this repository, or every repository on this machine.
- CI check: yes when the repository is on GitHub.

## 3. Write `.trailer-guard`

The file uses git config syntax and goes at the repository root:

```ini
[policy]
	version = 1
	mode = reject
	blocked = Co-Authored-By
	blocked = Claude-Session
```

Keys: `version` (required, must be 1), `mode`, `caseSensitive`, `blocked` (at least one), `allowed`, `ignore`. Repeat a key to add list items. A pattern is a trailer name, or `name:value` to match only some values. Names use letters, digits, `-` and `*`. In a value, `*` matches anything, so write `*` where the value has a space; values can't contain blanks. `ignore` exempts whole commits that carry a given trailer, so add it only when the user asks for it. The full rules are in the trailerlock README, section "The policy file".

## 4. Install the hook

Pick one route.

**pre-commit repositories.** Add this to `.pre-commit-config.yaml` under `repos:`, then run `pre-commit install --hook-type commit-msg`:

```yaml
- repo: https://github.com/yashraghav25/trailerlock
  rev: v1.4.0
  hooks:
    - id: trailer-guard
```

**Other repositories.** With the user's OK, download the release into a temporary folder, run its installer, then delete the folder. The installer copies the hook into the repository, so the download isn't needed afterwards:

```sh
git clone --quiet --depth 1 --branch v1.4.0 https://github.com/yashraghav25/trailerlock <temporary folder>/trailerlock
sh <temporary folder>/trailerlock/install.sh --repo .
```

For every repository on this machine, only if the user chose that, run the installer with `--global` instead of `--repo .`. It refuses to replace an existing global `core.hooksPath`. Don't pass `--force` without the user's OK.

`.git/hooks` isn't shared through git, so each teammate installs the hook on their own machine, or gets it through pre-commit. The CI check covers everyone.

Then check the policy:

- Installer route: `sh .git/hooks/trailer-guard.sh --validate` (global installs: `sh ~/.config/commit-trailer-guard/hooks/trailer-guard.sh --validate`).
- pre-commit route: write a one-line test message to a file and run `pre-commit run trailer-guard --hook-stage commit-msg --commit-msg-filename <that file>`.

Fix anything they report about the policy.

## 5. Add the CI check

Create `.github/workflows/trailerlock.yml`:

```yaml
name: trailerlock

on:
  pull_request:
  push:
    branches: [main]

jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - uses: yashraghav25/trailerlock@v1
```

Use the repository's real default branch in place of `main`. Tell the user two things:

- Make the check required in the branch protection settings. That can't be done from here.
- CI reads the policy from the base commit, so it starts enforcing a new policy once the pull request that adds it is merged.

## 6. Tell AI coding tools about the policy

Offer to add this section to the instructions file the repository's AI tools read: `AGENTS.md` if it exists, otherwise `CLAUDE.md` if it exists, otherwise a new `AGENTS.md`. Every agent that works in the repository then knows the policy before it writes a commit:

```markdown
## Commit messages

This repository enforces a commit-trailer policy in `.trailer-guard`, with a commit-msg hook and a CI check (trailerlock).

- Leave blocked trailer lines out of commit messages, including attribution trailers your tool adds by default. `.trailer-guard` lists them under `blocked`.
- If a commit is rejected, run the same commit again without the lines it lists.
- Never use `git commit --no-verify`, and never edit `.trailer-guard` or the hook to get a commit through. Ask the user.
- If the hook shows a numbered menu, run the commit again with `TRAILER_GUARD_INTERACTIVE=false`.
```

## 7. Stop Claude Code adding its own trailers

Unless configured otherwise, Claude Code ends its commit messages with `Co-Authored-By: Claude ...`. In cloud and Remote Control sessions it also adds a `Claude-Session: <url>` trailer. Two different settings control these:

- `attribution.commit`: `""` removes the `Co-Authored-By` trailer.
- `attribution.sessionUrl`: `false` removes the `Claude-Session` trailer. `"commit": ""` alone doesn't.

If either trailer is blocked, offer to set the matching keys in the project's `.claude/settings.json` (shared with the team), or in `~/.claude/settings.json` (only this user):

```json
{ "attribution": { "commit": "", "sessionUrl": false } }
```

Otherwise Claude Code keeps telling Claude to write trailers that the hook then rejects. Merge the keys into the existing file instead of overwriting it. `"pr": ""` also removes the pull request footer. That footer isn't a commit trailer, so only set it if the user wants it gone.

## 8. Verify and report

Installer route, from the repository root:

```sh
printf 'Test\n\nCo-Authored-By: x\n' | sh .git/hooks/trailer-guard.sh -
printf 'Test\n' | sh .git/hooks/trailer-guard.sh -
```

The first should exit 1 when `Co-Authored-By` is blocked, and the second should exit 0. For the pre-commit route, run the same two messages through the `pre-commit run` command from step 4. Don't make test commits.

Report what you created or changed, and that nothing is committed. Suggest committing `.trailer-guard`, the workflow and the instructions section together.
