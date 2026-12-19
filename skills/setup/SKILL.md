---
name: setup
description: Set up trailerlock in a git repository so commit messages can't carry unwanted trailers such as Co-Authored-By, Claude-Session or Generated-By. Writes a .trailer-guard policy, installs the commit-msg hook, adds the GitHub Actions check, and can stop Claude Code adding its own Co-Authored-By trailer. Use when the user asks to block, forbid, strip or police commit trailers or AI attribution lines, or to set up or change trailer-guard.
---

# Set up trailerlock

The scripts ship with this plugin:

- Guard: `${CLAUDE_PLUGIN_ROOT}/hooks/trailer-guard.sh`
- Installer: `${CLAUDE_PLUGIN_ROOT}/install.sh`
- Examples: `${CLAUDE_PLUGIN_ROOT}/examples/`
- Full reference: `${CLAUDE_PLUGIN_ROOT}/README.md`

If those paths don't exist (this skill was copied without its plugin), ask the user before cloning https://github.com/yashraghav25/trailerlock into a temporary folder, then use the same files from there.

Run every script with `sh`, from the repository root. That works on Linux, macOS and Windows (Git Bash).

## 1. Look at the repository

Run `git rev-parse --show-toplevel` and work from that folder. Check for:

- `.trailer-guard`: a policy already exists. Show it with `sh "${CLAUDE_PLUGIN_ROOT}/hooks/trailer-guard.sh" --validate` and ask what to change. Don't start over.
- `.pre-commit-config.yaml`: the repository uses the pre-commit framework. Install the hook through it.
- `git config core.hooksPath` returns a value (husky, lefthook): the installer's repo mode writes into that folder. Tell the user.
- A GitHub remote or `.github/workflows/`: offer the CI check.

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

Keys: `version` (required, must be 1), `mode`, `caseSensitive`, `blocked` (at least one), `allowed`, `ignore`. Repeat a key to add list items. A pattern is a trailer name, or `name:value` to match only some values. In a value, `*` matches anything, so write `*` where the value has a space; values can't contain blanks. `ignore` exempts whole commits that carry a given trailer, so add it only when the user asks for it. The exact rules are in the README section "The policy file".

Check it with `sh "${CLAUDE_PLUGIN_ROOT}/hooks/trailer-guard.sh" --validate` and fix anything it reports.

## 4. Install the hook

- pre-commit repositories: add this to `.pre-commit-config.yaml`, then run `pre-commit install --hook-type commit-msg`:

  ```yaml
  - repo: https://github.com/yashraghav25/trailerlock
    rev: v1.3.0
    hooks:
      - id: trailer-guard
  ```

- Other repositories: `sh "${CLAUDE_PLUGIN_ROOT}/install.sh" --repo .`
- Every repository on this machine, only if the user chose that: `sh "${CLAUDE_PLUGIN_ROOT}/install.sh" --global`. It refuses to replace an existing global `core.hooksPath`. Don't pass `--force` without the user's OK.

The installer copies the guard, so the hook keeps working if the plugin is removed. `.git/hooks` isn't shared through git, so each teammate installs the hook on their own machine (or gets it through pre-commit). The CI check covers everyone.

## 5. Add the CI check

Copy `${CLAUDE_PLUGIN_ROOT}/examples/github-workflow.yml` to `.github/workflows/trailerlock.yml`.

Tell the user two things:

- Make the check required in the branch protection settings. That can't be done from here.
- CI reads the policy from the base commit, so it starts enforcing a new policy once the pull request that adds it is merged.

## 6. Stop Claude Code adding its own trailers

Unless configured otherwise, Claude Code ends its commit messages with `Co-Authored-By: Claude ...`. In cloud and Remote Control sessions it also adds a `Claude-Session: <url>` trailer. Two different settings control these:

- `attribution.commit`: `""` removes the `Co-Authored-By` trailer.
- `attribution.sessionUrl`: `false` removes the `Claude-Session` trailer. `"commit": ""` alone doesn't.

If either trailer is blocked, offer to set the matching keys in the project's `.claude/settings.json` (shared with the team), or in `~/.claude/settings.json` (only this user):

```json
{ "attribution": { "commit": "", "sessionUrl": false } }
```

Otherwise Claude Code keeps telling Claude to write trailers the hook then rejects. Merge the keys into the existing file instead of overwriting it. `"pr": ""` also removes the pull request footer. That footer isn't a commit trailer, so only set it if the user wants it gone.

## 7. Verify and report

From the repository root:

```sh
printf 'Test\n\nCo-Authored-By: x\n' | sh "${CLAUDE_PLUGIN_ROOT}/hooks/trailer-guard.sh" -
printf 'Test\n' | sh "${CLAUDE_PLUGIN_ROOT}/hooks/trailer-guard.sh" -
```

The first should exit 1 when `Co-Authored-By` is blocked, and the second should exit 0. Don't make test commits.

Report what you created or changed, and that nothing is committed. Suggest committing `.trailer-guard` and the workflow together.
